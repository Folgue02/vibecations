require "test_helper"

# Trip-scoped detail and form URLs are never standalone pages: each answers with
# the trip page carrying exactly one open dialog (see TripPage#render_overlay),
# while a click-through — which carries a Turbo-Frame header — still gets just
# the cheap dialog.
class TripOverlaysTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice) # author of beach
    @bob = users(:bob)     # guide on beach
    @carol = users(:carol) # on no trip at all
    @beach = vacations(:beach)
    @event = events(:snorkeling)
    @stay = @beach.stays.create!(name: "Seaside flat", start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 4))
  end

  def overlay_urls
    { "event detail" => event_path(@event),
      "stay detail" => stay_path(@stay),
      "new event" => new_vacation_event_path(@beach),
      "edit event" => edit_event_path(@event),
      "new stay" => new_vacation_stay_path(@beach),
      "edit stay" => edit_stay_path(@stay),
      "new travel plan" => new_vacation_travel_plan_path(@beach),
      "edit vacation" => edit_vacation_path(@beach) }
  end

  test "every trip-scoped URL renders the trip page with one open overlay" do
    sign_in @alice
    overlay_urls.each do |what, url|
      get url
      assert_response :success, "#{what} should render"
      assert_select "h1", text: @beach.name, message: "#{what} should keep the trip hero"
      assert_select "[data-controller~=?]", "tabs", message: "#{what} should keep the trip shell"
      assert_select "dialog.form-modal", 1, "#{what} should open exactly one overlay"
    end
  end

  test "a click-through gets the dialog alone, not a whole trip page" do
    sign_in @alice
    overlay_urls.each do |what, url|
      get url, headers: { "Turbo-Frame" => "modal" }
      assert_response :success
      assert_select "turbo-frame#modal dialog.form-modal", 1, "#{what} should answer with the modal frame"
      assert_select "h1", false, "#{what} should not render the trip page for a frame request"
    end
  end

  test "a stranger is refused every trip-scoped URL" do
    sign_in @carol
    overlay_urls.each_value do |url|
      get url
      assert_response :forbidden
    end
  end

  test "the author's edit overlay works on a preplan trip, which has no itinerary" do
    @beach.update!(status: :preplan)
    sign_in @alice
    get edit_vacation_path(@beach)
    assert_response :success
    assert_select "dialog.form-modal", 1
    assert_select "h1", text: @beach.name
  end
end
