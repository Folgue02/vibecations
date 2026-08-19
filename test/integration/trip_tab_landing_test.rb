require "test_helper"

# The trip page picks its open panel server-side, from ?tab= — a fragment never
# reaches the server, so it can't survive the redirect that follows a write.
# These are the no-JS half of that contract: which panel the HTML ships open,
# and which tab every trip-scoped write names on its way back.
class TripTabLandingTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @beach = vacations(:beach)
    sign_in @alice
  end

  # ---- Which panel the page ships open ---------------------------------
  test "a trip with no tab named lands on Home" do
    get vacation_path(@beach)
    assert_open_panel "home"
  end

  test "?tab= opens that panel and hides Home" do
    get vacation_path(@beach, tab: "stays")
    assert_open_panel "stays"
  end

  test "an unknown tab falls back to Home" do
    get vacation_path(@beach, tab: "nonsense")
    assert_open_panel "home"
  end

  test "a deep-linked item opens the trip page on the tab that owns it" do
    get event_path(events(:snorkeling))
    assert_open_panel "events"
    assert_select "dialog.form-modal"
  end

  test "the mobile trip bar is hidden on Home and rendered on every other tab" do
    get vacation_path(@beach)
    assert_select ".trip-bar[hidden]"

    get vacation_path(@beach, tab: "events")
    assert_select ".trip-bar[hidden]", false
  end

  # ---- Which tab each write names --------------------------------------
  test "event writes come back to Events" do
    event = events(:snorkeling)
    post vacation_events_path(@beach), params: { event: { name: "Kayaking", kind: "activity" } }
    assert_redirected_to vacation_path(@beach, tab: "events")

    patch event_path(event), params: { event: { name: "Snorkelling" } }
    assert_redirected_to vacation_path(@beach, tab: "events")

    suggestion = @beach.events.create!(name: "Museum", kind: :activity,
                                       suggested_by: @bob, status: :suggested)
    patch approve_event_path(suggestion)
    assert_redirected_to vacation_path(@beach, tab: "events")

    delete event_path(event)
    assert_redirected_to vacation_path(@beach, tab: "events")
  end

  test "stay writes come back to Stays" do
    stay = @beach.stays.create!(name: "Villa", start_date: @beach.start_date, end_date: @beach.start_date + 1)
    post vacation_stays_path(@beach), params: { stay: { name: "Hostel", start_date: @beach.start_date, end_date: @beach.start_date + 1 } }
    assert_redirected_to vacation_path(@beach, tab: "stays")

    suggestion = @beach.stays.create!(name: "Cabin", start_date: @beach.start_date, end_date: @beach.start_date + 1,
                                      suggested_by: @bob, status: :suggested)
    patch approve_stay_path(suggestion)
    assert_redirected_to vacation_path(@beach, tab: "stays")

    delete stay_path(stay)
    assert_redirected_to vacation_path(@beach, tab: "stays")
  end

  # The roster is the mobile Members panel *or* the desktop rail, and the server
  # can't tell which you're looking at. Naming `tab: "members"` would land a
  # desktop reader on a blank column (the panel is `lg:hidden`), so these go back
  # where they came from.
  test "membership writes return to the page they were made from" do
    carol = users(:carol)
    membership = @beach.memberships.find_by(user: @bob)
    from = vacation_path(@beach, tab: "events")

    post vacation_memberships_path(@beach), params: { user_id: carol.id, role: "tourist" },
         headers: { "HTTP_REFERER" => from }
    assert_redirected_to from

    patch membership_path(membership), params: { membership: { role: "tourist" } },
          headers: { "HTTP_REFERER" => from }
    assert_redirected_to from

    delete membership_path(membership), headers: { "HTTP_REFERER" => from }
    assert_redirected_to from
  end

  test "a membership write with no referrer falls back to Home, which renders at every width" do
    delete membership_path(@beach.memberships.find_by(user: @bob))
    assert_redirected_to vacation_path(@beach)
    follow_redirect!
    assert_open_panel "home"
  end

  # Phase-blind tabs: every one of these names a panel vacations/show doesn't
  # render for that phase, and would otherwise ship a page with nothing visible.
  test "a tab that doesn't exist in this phase falls back to Home" do
    preplan = @alice.vacations.create!(name: "Someday", status: :preplan)
    %w[events stays travel now summary].each do |tab|
      get vacation_path(preplan, tab: tab)
      assert_open_panel "home"
    end

    %w[dates vision now summary].each do |tab|
      get vacation_path(@beach, tab: tab) # planning
      assert_open_panel "home"
    end

    @beach.update!(status: :on_course)
    get vacation_path(@beach, tab: "now")
    assert_open_panel "now"
    get vacation_path(@beach, tab: "summary")
    assert_open_panel "home"

    @beach.update!(status: :finished)
    get vacation_path(@beach, tab: "summary")
    assert_open_panel "summary"
    get vacation_path(@beach, tab: "now")
    assert_open_panel "home"
  end

  test "the tabs a phase does have still open" do
    preplan = @alice.vacations.create!(name: "Someday", status: :preplan)
    %w[dates vision finances chat].each do |tab|
      get vacation_path(preplan, tab: tab)
      assert_open_panel tab
    end
  end

  test "preplan votes come back to the tab they were cast on" do
    trip = @alice.vacations.create!(name: "Someday", status: :preplan)
    trip.memberships.create!(user: @bob, role: :tourist, status: :accepted)
    proposal = trip.date_proposals.create!(proposed_by: @bob, start_date: Date.new(2026, 9, 1), end_date: Date.new(2026, 9, 7))
    vision = trip.visions.create!(proposed_by: @bob, body: "Somewhere quiet")

    post vote_date_proposal_path(proposal)
    assert_redirected_to vacation_path(trip, tab: "dates")

    post vote_vision_path(vision)
    assert_redirected_to vacation_path(trip, tab: "vision")
  end

  test "a phase transition lands on Home, where the phase cards live" do
    @beach.update!(status: :planning, start_date: Date.current, end_date: Date.current + 3)
    patch start_vacation_path(@beach)
    assert_redirected_to vacation_path(@beach)

    patch finish_vacation_path(@beach)
    assert_redirected_to vacation_path(@beach)

    patch reopen_vacation_path(@beach)
    assert_redirected_to vacation_path(@beach)
  end

  private

  # The open panel is the one *without* the hidden attribute.
  def assert_open_panel(name)
    assert_response :success
    assert_select "[data-tabs-target='panel'][data-tab-name='#{name}']:not([hidden])"
    assert_select "[data-tabs-target='panel']:not([hidden])", 1
  end
end
