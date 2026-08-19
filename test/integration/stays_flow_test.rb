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
    line = channel.messages.where(system: true).order(:id).last
    assert_equal @bob, line.user
    assert_match "added the stay", line.body

    # It renders on the channel (and is a log line, not a normal message).
    get conversation_path(channel)
    assert_response :success
    assert_match "added the stay", response.body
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
end
