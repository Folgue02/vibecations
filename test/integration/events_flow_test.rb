require "test_helper"

class EventsFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
    @beach = vacations(:beach) # author: alice, member: bob
  end

  test "the new event page renders for a participant" do
    sign_in @bob
    get new_vacation_event_path(@beach)
    assert_response :success
    assert_select "form"
  end

  test "a stranger cannot open the new event page" do
    sign_in @carol
    get new_vacation_event_path(@beach)
    assert_response :forbidden
  end

  test "a member can add an event" do
    sign_in @bob
    assert_difference -> { @beach.events.count }, 1 do
      post vacation_events_path(@beach), params: {
        event: { name: "Kayaking", kind: "activity", expected_price: "30" }
      }
    end
    assert_redirected_to @beach
  end

  test "a member can add a timed event with a duration" do
    sign_in @bob
    post vacation_events_path(@beach), params: {
      event: {
        name: "Kayaking", kind: "activity", location: "Coral Bay",
        start_at_local: "2026-08-02T09:00", end_mode: "duration", duration_amount: "3"
      }
    }
    assert_redirected_to @beach
    event = @beach.events.order(:created_at).last
    assert_equal "Coral Bay", event.location
    assert_equal Time.zone.local(2026, 8, 2, 12, 0), event.ends_at
  end

  test "a tourist cannot add an event" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in @carol
    get new_vacation_event_path(@beach)
    assert_response :forbidden
    assert_no_difference -> { @beach.events.count } do
      post vacation_events_path(@beach), params: { event: { name: "Sneaky", kind: "place" } }
    end
    assert_response :forbidden
  end

  test "a stranger cannot add an event" do
    sign_in @carol
    assert_no_difference -> { @beach.events.count } do
      post vacation_events_path(@beach), params: {
        event: { name: "Sneaky", kind: "place" }
      }
    end
    assert_response :forbidden
  end

  test "an invalid event re-renders the new event form" do
    sign_in @alice
    post vacation_events_path(@beach), params: { event: { name: "", kind: "activity" } }
    assert_response :unprocessable_entity
    assert_select "form"
  end

  test "a participant can remove an event" do
    event = events(:snorkeling)
    sign_in @alice
    assert_difference -> { Event.count }, -1 do
      delete event_path(event)
    end
    assert_redirected_to @beach
  end
end
