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
end
