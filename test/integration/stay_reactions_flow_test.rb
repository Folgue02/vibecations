require "test_helper"

class StayReactionsFlowTest < ActionDispatch::IntegrationTest
  setup do
    @bob = users(:bob)     # accepted guide of the beach trip → a participant
    @carol = users(:carol) # not on the trip
    @beach = vacations(:beach)
    @stay = @beach.stays.create!(name: "Hotel", start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 3))
  end

  test "a participant toggles their reaction on a stay on and then off" do
    sign_in @bob
    assert_difference -> { Reaction.count }, 1 do
      post react_stay_path(@stay), params: { reaction: "cozy" }
    end
    assert_difference -> { Reaction.count }, -1 do
      post react_stay_path(@stay), params: { reaction: "cozy" }
    end
  end

  test "choosing a different stay reaction switches without adding a second" do
    sign_in @bob
    post react_stay_path(@stay), params: { reaction: "cozy" }
    assert_no_difference -> { Reaction.count } do
      post react_stay_path(@stay), params: { reaction: "dirty" }
    end
    @stay.reload
    assert_equal "dirty", @stay.user_reaction(@bob)
    assert_equal 1, @stay.reaction_count(:negative)
  end

  test "an event reaction key is rejected on a stay" do
    sign_in @bob
    assert_no_difference -> { Reaction.count } do
      post react_stay_path(@stay), params: { reaction: "fun" } # an event-only key
    end
    assert_response :unprocessable_entity
  end

  test "toggling a stay reaction replaces the stay card via turbo stream" do
    sign_in @bob
    post react_stay_path(@stay), params: { reaction: "pretty" },
         headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :success
    assert_match "turbo-stream", response.body
    assert_match "stay_#{@stay.id}", response.body
  end

  test "a non-participant cannot react to a stay" do
    sign_in @carol
    post react_stay_path(@stay), params: { reaction: "cozy" }
    assert_response :forbidden
  end
end
