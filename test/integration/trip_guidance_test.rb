require "test_helper"

# "What you can do" as it reaches the page: which rows a given reader gets, the
# "You're all set" state, and the dismissal preference — which belongs to the
# person and therefore follows them onto every trip.
class TripGuidanceRenderingTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)   # author of beach
    @bob = users(:bob)       # guide on beach
    @carol = users(:carol)
    @beach = vacations(:beach) # planning
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted, invited_by: @alice)
  end

  test "the same trip teaches a tourist and an organiser different things" do
    sign_in @carol
    get vacation_path(@beach)
    assert_select "[data-home-card=guidance]"
    assert_select "[data-home-card=guidance]", text: /Suggest a place to stay/
    assert_select "[data-home-card=guidance]", text: /Set a budget target/, count: 0

    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card=guidance]", text: /Set a budget target/
    assert_select "[data-home-card=guidance]", text: /Suggest a place to stay/, count: 0
  end

  test "a row is a link into the tab that owns it" do
    sign_in @carol
    get vacation_path(@beach)
    assert_select "[data-home-card=guidance] a[href=?]", vacation_path(@beach, tab: "travel")
  end

  test "a row that has been done leaves" do
    sign_in @carol
    get vacation_path(@beach)
    assert_select "[data-home-card=guidance]", text: /Share your arrival/

    @beach.travel_plans.create!(user: @carol, arrival_on: @beach.start_date)
    get vacation_path(@beach)
    assert_select "[data-home-card=guidance]", text: /Share your arrival/, count: 0
  end

  test "nothing left to teach renders as a state of its own" do
    # Alice's only planning item is the budget target.
    @beach.update!(budget: 900)
    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card=guidance] [data-guidance-empty]", text: /You're all set/
  end

  test "a finished trip has nothing to offer, so it says so" do
    @beach.update!(status: :finished)
    sign_in @carol
    get vacation_path(@beach)
    assert_select "[data-home-card=guidance] [data-guidance-empty]", text: /You're all set/
  end

  # ---- Dismissal --------------------------------------------------------

  test "dismissing hides tips on every trip, and is restorable" do
    other = Vacation.create!(name: "Second trip", author: @carol, start_date: Date.current + 40)
    sign_in @carol
    get vacation_path(@beach)
    assert_select "[data-home-card=guidance]"

    patch tips_settings_path, params: { user: { hide_trip_tips: "1" } },
          headers: { "HTTP_REFERER" => vacation_path(@beach) }
    assert_redirected_to vacation_path(@beach)
    assert @carol.reload.hide_trip_tips?

    get vacation_path(@beach)
    assert_select "[data-home-card=guidance]", count: 0
    assert_select "[data-home-card=guidance-dismissed]", text: /hidden on all your trips/

    # A different trip, same person: still hidden.
    get vacation_path(other)
    assert_select "[data-home-card=guidance]", count: 0

    # And back on from Settings.
    patch tips_settings_path, params: { user: { hide_trip_tips: "0" } }
    assert_not @carol.reload.hide_trip_tips?
    get vacation_path(@beach)
    assert_select "[data-home-card=guidance]"
  end

  test "the dismissed line stays quiet when it isn't hiding anything" do
    @beach.update!(budget: 900) # alice has nothing left to be taught
    @alice.update!(hide_trip_tips: true)
    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card=guidance-dismissed]", count: 0
    assert_select "[data-home-card=guidance]", count: 0
  end

  test "dismissal is one person's, not everyone's" do
    @carol.update!(hide_trip_tips: true)
    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card=guidance]"
  end

  test "the settings page carries the switch back on" do
    sign_in @carol
    get settings_path
    assert_select "form[action=?]", tips_settings_path
    assert_select "#show_trip_tips[checked]"

    @carol.update!(hide_trip_tips: true)
    get settings_path
    assert_select "#show_trip_tips[checked]", count: 0
  end

  test "a dismissed preplan reader still gets the line back to Settings" do
    # Regression: the chat_posted shortcut faked "already posted" for anyone who
    # had hidden tips, which also removed that item — so a preplan reader whose
    # only item was "say hello" saw no block and no way back.
    @beach.update!(status: :preplan)
    @beach.date_proposals.create!(proposed_by: @carol, start_date: Date.current + 30,
                                  end_date: Date.current + 37)
    @carol.update!(hide_trip_tips: true)

    sign_in @carol
    get vacation_path(@beach)

    assert_select "[data-home-card='guidance-dismissed']", 1
    assert_select "[data-home-card='guidance-dismissed']", text: /Tips are hidden/
  end
end
