require "test_helper"

class EventsFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
    @beach = vacations(:beach) # author: alice, member: bob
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

  test "a stranger cannot add an event" do
    sign_in @carol
    assert_no_difference -> { @beach.events.count } do
      post vacation_events_path(@beach), params: {
        event: { name: "Sneaky", kind: "place" }
      }
    end
    assert_response :forbidden
  end

  test "an invalid event re-renders the vacation page" do
    sign_in @alice
    post vacation_events_path(@beach), params: { event: { name: "", kind: "activity" } }
    assert_response :unprocessable_entity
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
