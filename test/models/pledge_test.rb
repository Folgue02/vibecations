require "test_helper"

class PledgeTest < ActiveSupport::TestCase
  setup do
    @vacation = vacations(:beach)
    @bob = users(:bob)
  end

  test "amount cannot be negative" do
    pledge = @vacation.pledges.build(user: @bob, amount: -1)
    assert_not pledge.valid?
    assert_includes pledge.errors[:amount], "must be greater than or equal to 0"
  end

  test "one pledge per user per vacation" do
    @vacation.pledges.create!(user: @bob, amount: 100)
    dup = @vacation.pledges.build(user: @bob, amount: 50)
    assert_not dup.valid?
    assert_includes dup.errors[:user_id], "has already been taken"
  end
end
