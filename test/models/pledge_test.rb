require "test_helper"

class PledgeTest < ActiveSupport::TestCase
  setup do
    @vacation = vacations(:beach)
    @bob = users(:bob)
  end

  test "amount must be a positive number" do
    [ -1, 0 ].each do |amount|
      pledge = @vacation.pledges.build(user: @bob, amount: amount)
      assert_not pledge.valid?, "#{amount} is not a promise"
      assert_includes pledge.errors[:amount], "must be greater than 0"
    end
  end

  test "one pledge per user per vacation" do
    @vacation.pledges.create!(user: @bob, amount: 100)
    dup = @vacation.pledges.build(user: @bob, amount: 50)
    assert_not dup.valid?
    assert_includes dup.errors[:user_id], "has already been taken"
  end

  # A pledge belongs to a participant, so it goes when the membership does —
  # otherwise Funds and "pledged by N of M" count someone who isn't on the trip.
  test "leaving the trip takes your pledge with you" do
    @vacation.pledges.create!(user: @bob, amount: 300)

    assert_difference -> { @vacation.pledges.count }, -1 do
      memberships(:bob_in_beach).destroy!
    end
    assert_equal 0, @vacation.reload.funds
  end

  test "a pledge on another trip survives leaving this one" do
    other = vacations(:mountains) # bob's own trip, alice a member
    other.memberships.create!(user: users(:alice), role: :tourist, status: :accepted)
    other.pledges.create!(user: @bob, amount: 50)
    @vacation.pledges.create!(user: @bob, amount: 300)

    memberships(:bob_in_beach).destroy!
    assert_equal 50, other.reload.funds
  end
end
