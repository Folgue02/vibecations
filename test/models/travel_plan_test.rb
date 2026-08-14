require "test_helper"

class TravelPlanTest < ActiveSupport::TestCase
  setup do
    @beach = vacations(:beach)
    @bob = users(:bob)
  end

  test "one travel plan per user per vacation" do
    @beach.travel_plans.create!(user: @bob, arrival_on: Date.new(2026, 8, 1))
    dup = @beach.travel_plans.build(user: @bob)
    assert_not dup.valid?
    assert_includes dup.errors[:user_id], "has already been taken"
  end

  test "leg predicates reflect which legs are set" do
    plan = @beach.travel_plans.build(user: @bob)
    assert_not plan.any_leg?

    plan.arrival_on = Date.new(2026, 8, 1)
    assert plan.arrival?
    assert_not plan.departure?
    assert plan.any_leg?
  end
end
