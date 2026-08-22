require "test_helper"

class TravelPlansFlowTest < ActionDispatch::IntegrationTest
  setup do
    @beach = vacations(:beach) # author alice, guide bob
    @bob = users(:bob)
    @carol = users(:carol)
  end

  test "a participant sets, upserts, updates and clears their own travel" do
    sign_in @bob
    assert_difference -> { @beach.travel_plans.count }, 1 do
      post vacation_travel_plans_path(@beach), params: {
        travel_plan: { arrival_on: "2026-08-01", arrival_time: "10:00", arrival_place: "Airport" }
      }
    end
    plan = @beach.travel_plans.find_by(user: @bob)
    assert_equal Date.new(2026, 8, 1), plan.arrival_on

    # a second create is an upsert that leaves untouched legs alone
    assert_no_difference -> { @beach.travel_plans.count } do
      post vacation_travel_plans_path(@beach), params: { travel_plan: { departure_on: "2026-08-08" } }
    end
    plan.reload
    assert_equal Date.new(2026, 8, 8), plan.departure_on
    assert_equal Date.new(2026, 8, 1), plan.arrival_on # kept

    patch travel_plan_path(plan), params: { travel_plan: { arrival_place: "Station" } }
    assert_equal "Station", plan.reload.arrival_place

    assert_difference -> { @beach.travel_plans.count }, -1 do
      delete travel_plan_path(plan)
    end
  end

  test "a member cannot edit someone else's travel" do
    others = @beach.travel_plans.create!(user: @beach.author, arrival_on: Date.new(2026, 8, 1))
    sign_in @bob
    patch travel_plan_path(others), params: { travel_plan: { arrival_on: "2026-08-05" } }
    assert_response :forbidden
    assert_equal Date.new(2026, 8, 1), others.reload.arrival_on
  end

  test "a non-participant cannot set travel" do
    sign_in @carol # not on this trip
    post vacation_travel_plans_path(@beach), params: { travel_plan: { arrival_on: "2026-08-01" } }
    assert_response :forbidden
  end

  test "travel isn't editable during preplan" do
    @beach.update!(status: :preplan)
    sign_in @bob
    post vacation_travel_plans_path(@beach), params: { travel_plan: { arrival_on: "2026-08-01" } }
    assert_response :forbidden
  end

  test "locking travel on-course blocks changes" do
    @beach.update!(status: :on_course, lock_travel_when_started: true)
    sign_in @bob
    post vacation_travel_plans_path(@beach), params: { travel_plan: { arrival_on: "2026-08-01" } }
    assert_response :forbidden
  end

  test "the travel tab renders another member's boarding pass" do
    @beach.travel_plans.create!(user: @beach.author, arrival_on: Date.new(2026, 8, 1), arrival_place: "Rome Airport")
    sign_in @bob
    get vacation_path(@beach)
    assert_response :success
    assert_match "Rome Airport", response.body
    assert_match "Arrival", response.body
  end
  test "you can answer that you are not travelling, and it is stored as an answer" do
    sign_in @bob
    post vacation_travel_plans_path(@beach), params: {
      travel_plan: { arrival_state: "not_travelling", departure_on: "2026-08-08" }
    }
    plan = @beach.travel_plans.find_by(user: @bob)

    assert plan.arrival_answered?
    assert_nil plan.arrival_on
    assert_equal Date.new(2026, 8, 8), plan.departure_on
  end

  test "switching to not travelling drops the journey you had entered" do
    sign_in @bob
    plan = @beach.travel_plans.create!(user: @bob, arrival_on: Date.new(2026, 8, 1),
                                       arrival_place: "Airport", arrival_reference: "TP1234")
    patch travel_plan_path(plan), params: { travel_plan: { arrival_state: "not_travelling" } }

    assert_nil plan.reload.arrival_on
    assert_nil plan.arrival_place
    assert_nil plan.arrival_reference
  end

  test "the trip page distinguishes not travelling from not having answered" do
    # alice is the author and shares nothing; bob lives there.
    @beach.travel_plans.create!(user: @bob, arrival_state: "not_travelling",
                                departure_on: Date.new(2026, 8, 8),
                                departure_mode: "plane", departure_reference: "TP1234")
    sign_in @bob
    get vacation_path(@beach)

    assert_response :success
    assert_match "Already there", response.body
    assert_match "No travel shared", response.body, "alice still hasn't said"
    assert_match "TP1234", response.body
  end

  test "travelling with no date yet is simply not an answer" do
    sign_in @bob
    post vacation_travel_plans_path(@beach), params: {
      travel_plan: { arrival_state: "scheduled", arrival_mode: "plane", arrival_reference: "TP1234" }
    }
    plan = @beach.travel_plans.find_by(user: @bob)

    # Every surface asks the same thing — do we know when to expect them — and the
    # answer here is no, exactly as if they hadn't replied.
    assert_not plan.arrival_answered?
    assert plan.arrival_unset?
    assert_equal "TP1234", plan.arrival_reference, "what they typed survives as a draft"
  end

  test "a car never carries a flight number" do
    sign_in @bob
    post vacation_travel_plans_path(@beach), params: {
      travel_plan: { arrival_on: "2026-08-01", arrival_mode: "plane", arrival_reference: "TP1234" }
    }
    plan = @beach.travel_plans.find_by(user: @bob)
    assert_equal "TP1234", plan.arrival_reference

    patch travel_plan_path(plan), params: { travel_plan: { arrival_mode: "car" } }
    assert_nil plan.reload.arrival_reference
  end

  test "a mode is never assumed" do
    sign_in @bob
    post vacation_travel_plans_path(@beach), params: { travel_plan: { arrival_on: "2026-08-01" } }

    # Defaulting this to "plane" would have the card claim they flew.
    assert_nil @beach.travel_plans.find_by(user: @bob).arrival_mode
  end

  test "the card collapses to a row when neither leg is a journey" do
    plan = @beach.travel_plans.create!(user: @bob, arrival_state: "not_travelling",
                                       departure_state: "not_travelling")
    assert_not plan.pass?

    plan.update!(departure_on: Date.new(2026, 8, 8))
    assert plan.pass?, "one real leg is enough to keep the ticket"
  end
  test "over-long free text re-renders the form instead of erroring" do
    sign_in @bob
    post vacation_travel_plans_path(@beach), params: {
      travel_plan: { arrival_state: "not_travelling", arrival_note: "Q" * 300 }
    }
    assert_response :unprocessable_entity
  end

  test "leaving the trip takes your boarding pass with you" do
    membership = @beach.memberships.find_by(user: @bob)
    @beach.travel_plans.create!(user: @bob, arrival_on: @beach.start_date)

    # Otherwise Arrivals & departures lists someone who isn't on the trip.
    assert_difference -> { @beach.travel_plans.count }, -1 do
      membership.destroy
    end
  end
end
