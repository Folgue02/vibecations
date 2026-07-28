require "test_helper"

class EventReactionsFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
    @beach = vacations(:beach) # author: alice, member: bob
    @event = @beach.events.create!(name: "Museum")
  end

  test "a participant toggles their reaction on and then off" do
    sign_in @bob
    assert_difference -> { EventReaction.count }, 1 do
      post react_event_path(@event), params: { reaction: "fun" }
    end
    assert_difference -> { EventReaction.count }, -1 do
      post react_event_path(@event), params: { reaction: "fun" }
    end
  end

  test "choosing a different reaction switches without adding a second" do
    sign_in @bob
    post react_event_path(@event), params: { reaction: "fun" }
    assert_no_difference -> { EventReaction.count } do
      post react_event_path(@event), params: { reaction: "boring" }
    end
    @event.reload
    assert_equal "boring", @event.user_reaction(@bob)
    assert_equal 0, @event.reaction_count(:positive)
    assert_equal 1, @event.reaction_count(:negative)
  end

  test "toggling responds with a turbo stream that replaces the card" do
    sign_in @bob
    post react_event_path(@event), params: { reaction: "fun" },
         headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :success
    assert_match "turbo-stream", response.body
    assert_match "event_#{@event.id}", response.body
  end

  test "an unknown reaction key is rejected" do
    sign_in @bob
    post react_event_path(@event), params: { reaction: "nope" }
    assert_response :unprocessable_entity
  end

  test "a non-participant cannot react" do
    sign_in @carol
    post react_event_path(@event), params: { reaction: "fun" }
    assert_response :forbidden
  end

  test "reactions are locked once the trip is finished" do
    @beach.update!(status: :finished)
    sign_in @bob
    assert_no_difference -> { EventReaction.count } do
      post react_event_path(@event), params: { reaction: "fun" }
    end
    assert_response :forbidden
  end
end
