require "test_helper"

class VacationTest < ActiveSupport::TestCase
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @vacation = Vacation.new(name: "Beach trip", start_date: Date.new(2026, 8, 1), author: @alice)
  end

  test "requires a name and start date" do
    @vacation.name = nil
    @vacation.start_date = nil
    assert_not @vacation.valid?
    assert_includes @vacation.errors[:name], "can't be blank"
    assert_includes @vacation.errors[:start_date], "can't be blank"
  end

  test "end date cannot precede start date" do
    @vacation.end_date = @vacation.start_date - 1
    assert_not @vacation.valid?
    assert_includes @vacation.errors[:end_date], "must be on or after the start date"
  end

  test "author and members are both participants" do
    @vacation.save!
    @vacation.memberships.create!(user: @bob, status: :accepted)

    assert @vacation.participant?(@alice)
    assert @vacation.participant?(@bob)
    assert_not @vacation.participant?(users(:carol))
    assert_not @vacation.participant?(nil)
  end

  test "a pending invitee is not yet a participant" do
    @vacation.save!
    @vacation.memberships.create!(user: @bob, status: :pending, invited_by: @alice)

    assert_not @vacation.participant?(@bob)
    assert_nil @vacation.role_of(@bob)
  end

  test "finance totals, over-budget and per-person split" do
    @vacation.save!
    @vacation.memberships.create!(user: @bob, status: :accepted) # 2 people total
    @vacation.update!(budget: 500)
    @vacation.events.create!(name: "Museum", expected_price: 100)
    @vacation.stays.create!(name: "Hotel", start_date: @vacation.start_date,
                            end_date: @vacation.start_date + 2, price: 150, per_day: false)
    @vacation.expenses.create!(name: "Food", amount: 300)

    assert_equal 550, @vacation.planned_total # 100 + 150 + 300
    assert @vacation.over_budget?
    assert_equal(-50, @vacation.budget_remaining)
    assert_equal 275, @vacation.per_person_share # 550 / 2
  end

  test "role_of reports author, guide, and tourist" do
    @vacation.save!
    guide = @vacation.memberships.create!(user: @bob, role: :guide, status: :accepted)
    tourist = @vacation.memberships.create!(user: users(:carol), role: :tourist, status: :accepted)

    assert_equal :author, @vacation.role_of(@alice)
    assert_equal :guide, @vacation.role_of(guide.user)
    assert_equal :tourist, @vacation.role_of(tourist.user)
    assert @vacation.manages_events?(guide.user)
    assert_not @vacation.manages_events?(tourist.user)
  end
end
