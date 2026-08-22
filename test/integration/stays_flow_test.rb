require "test_helper"

class StaysFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice) # author
    @bob = users(:bob)     # guide
    @carol = users(:carol)
    @beach = vacations(:beach)
  end

  test "a stay outside the trip's dates is flagged with a warning badge" do
    stay = @beach.stays.create!(name: "Hotel", start_date: @beach.start_date, end_date: @beach.end_date)
    stay.update_columns(end_date: Date.new(2026, 9, 1)) # past the trip's end
    sign_in @bob

    get stay_path(stay)
    assert_response :success
    assert_select "span", text: /Outside trip dates/
    assert_match "Move it back in range", response.body # the explanatory hover
  end

  test "a created stay records and shows its creator" do
    sign_in @bob
    post vacation_stays_path(@beach), params: { stay: { name: "Cabin", start_date: "2026-08-01", end_date: "2026-08-02" } }
    stay = @beach.stays.order(:created_at).last
    assert_equal @bob, stay.created_by

    get stay_path(stay)
    assert_select "dialog p", text: /Added by/
    assert_match @bob.display_name, response.body
  end

  test "adding a stay logs a muted system line in the general channel" do
    sign_in @bob
    channel = @beach.general_conversation
    assert_difference -> { channel.messages.where(system: true).count }, 1 do
      post vacation_stays_path(@beach), params: { stay: { name: "Seaside flat", start_date: "2026-08-01", end_date: "2026-08-04" } }
    end
    stay = @beach.stays.order(:created_at).last
    line = channel.messages.where(system: true).order(:id).last
    assert_equal @bob, line.user
    assert_equal "added the stay $[stay:#{stay.id}]", line.body
    assert_equal stay, line.message_references.sole.referenceable

    # It renders on the channel (and is a log line, not a normal message), with
    # the subject as a chip linking to the stay's sheet.
    get conversation_path(channel)
    assert_response :success
    assert_match "added the stay", response.body
    assert_select ".system-line a.mention[href=?]", stay_path(stay), text: "$Seaside flat"
  end

  test "a removal line names the stay in plain text rather than linking it" do
    stay = @beach.stays.create!(name: "Doomed flat", start_date: "2026-08-01", end_date: "2026-08-02")
    sign_in @bob
    delete stay_path(stay)

    line = @beach.general_conversation.messages.where(system: true).order(:id).last
    assert_equal "removed the stay “Doomed flat”", line.body
    assert_empty line.message_references, "a destroyed subject would only render as a broken chip"

    get conversation_path(@beach.general_conversation)
    assert_select ".system-line", text: /removed the stay “Doomed flat”/
    assert_select ".system-line .mention", count: 0
  end

  test "a log line follows its subject's current name, and remembers it once it is gone" do
    stay = @beach.stays.create!(name: "Old name", start_date: "2026-08-01", end_date: "2026-08-02")
    line = SystemMessage.post(@beach, @bob, "added the stay", subject: stay)
    sign_in @bob

    stay.update!(name: "Renamed villa")
    get conversation_path(@beach.general_conversation)
    assert_select ".system-line a.mention", text: "$Renamed villa" # a live target names itself

    # Deleted: the chip falls back to the label snapshotted when it was made —
    # the name as it read then, not the rename it never saw.
    stay.destroy
    get conversation_path(@beach.general_conversation)
    assert_select ".system-line .mention.mention-broken", text: "$Old name"
    assert_select ".system-line a.mention", count: 0

    # A row from before labels were stored still renders the old floor.
    line.message_references.sole.update_columns(label: nil)
    get conversation_path(@beach.general_conversation)
    assert_select ".system-line .mention.mention-broken", text: "$unknown"
  end

  test "a deleted subject's remembered name is escaped, not injected" do
    stay = @beach.stays.create!(name: "<img src=x onerror=alert(1)>",
                                start_date: "2026-08-01", end_date: "2026-08-02")
    SystemMessage.post(@beach, @bob, "added the stay", subject: stay)
    stay.destroy
    sign_in @bob

    get conversation_path(@beach.general_conversation)
    assert_select ".mention-broken", text: "$<img src=x onerror=alert(1)>" # the rendered text
    assert_no_match "<img src=x", response.body                            # never as markup
  end

  test "the stay form limits its date pickers to the trip's range" do
    sign_in @bob
    get new_vacation_stay_path(@beach)
    assert_response :success
    assert_select "input[name='stay[start_date]'][min='2026-08-01'][max='2026-08-08']"
    assert_select "input[name='stay[end_date]'][min='2026-08-01'][max='2026-08-08']"
  end

  test "a guide can add a stay" do
    sign_in @bob
    assert_difference -> { @beach.stays.count }, 1 do
      post vacation_stays_path(@beach), params: {
        stay: { name: "Seaside flat", start_date: "2026-08-01", end_date: "2026-08-04",
                price: "100", per_day: "1" }
      }
    end
    assert_redirected_to vacation_path(@beach, tab: "stays")
    assert_equal 300, @beach.stays.last.total_cost
  end

  # The detail URL is never a standalone page: it answers with the trip page and
  # the stay's sheet already open (see TripPage#render_overlay).
  test "a tourist who cannot edit can still view a stay's detail sheet" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    stay = @beach.stays.create!(name: "Hotel", start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 4))
    sign_in @carol
    get stay_path(stay)
    assert_response :success
    assert_select "dialog h2", text: stay.name
    assert_select "h1", text: @beach.name # the trip page is still there behind it
    assert_select "a[href=?]", edit_stay_path(stay), count: 0
  end

  test "a stranger cannot view a stay's detail sheet" do
    stay = @beach.stays.create!(name: "Hotel", start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 4))
    sign_in @carol # not on this trip
    get stay_path(stay)
    assert_response :forbidden
  end

  test "a tourist's stay comes in as a suggestion" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in @carol
    get new_vacation_stay_path(@beach)
    assert_response :success # tourists may propose

    assert_difference -> { @beach.stays.count }, 1 do
      post vacation_stays_path(@beach), params: { stay: { name: "Cabin", start_date: "2026-08-01", end_date: "2026-08-02" } }
    end
    stay = @beach.stays.order(:created_at).last
    assert stay.suggested?, "a tourist's stay should be a suggestion"
    assert_equal @carol, stay.suggested_by
  end

  test "a guide approves a suggested stay" do
    suggestion = @beach.stays.create!(name: "Cabin", start_date: Date.new(2026, 8, 1),
                                      end_date: Date.new(2026, 8, 2), status: :suggested, suggested_by: @carol)
    sign_in @bob # guide
    patch approve_stay_path(suggestion)
    assert suggestion.reload.confirmed?
  end

  test "a guide can edit and remove a stay" do
    stay = @beach.stays.create!(name: "Hotel", start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 4))
    sign_in @bob
    get edit_stay_path(stay)
    assert_response :success

    patch stay_path(stay), params: { stay: { name: "Hostel" } }
    assert_equal "Hostel", stay.reload.name

    assert_difference -> { Stay.count }, -1 do
      delete stay_path(stay)
    end
  end

  test "a name that looks like a marker stays literal text in the log" do
    # Removal lines quote the name, and a name is user-controlled — so a stay
    # called "$[stay:12]" would otherwise be interpreted as a mention of stay 12
    # and erase itself from the audit line. A marker with no reference row of its
    # own was never a mention.
    sign_in users(:alice)
    beach = vacations(:beach)
    target = beach.stays.create!(name: "Real Villa", created_by: users(:alice),
                                 start_date: beach.start_date, end_date: beach.start_date + 1)
    spoof = beach.stays.create!(name: "$[stay:#{target.id}]", created_by: users(:alice),
                                start_date: beach.start_date, end_date: beach.start_date + 1)

    delete stay_path(spoof)
    line = beach.general_conversation.messages.where(system: true).last
    assert_empty line.message_references

    get conversation_path(beach.general_conversation)
    assert_select ".system-line", text: /\$\[stay:#{target.id}\]/
    assert_select ".system-line .mention-broken", 0
  end
end
