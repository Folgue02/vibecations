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

  # ---- Lifecycle --------------------------------------------------------

  test "new vacations start in the planning state" do
    assert @vacation.planning?
    assert @vacation.editable?
  end

  test "can_start? only in planning and once the start date has arrived" do
    @vacation.start_date = Date.current + 3
    assert_not @vacation.can_start?, "should not start before the start date"

    @vacation.start_date = Date.current
    assert @vacation.can_start?, "should start once the start date arrives"

    @vacation.status = :on_course
    assert_not @vacation.can_start?, "already started"
  end

  test "can_finish? only on course and after the end date" do
    @vacation.status = :on_course
    @vacation.start_date = Date.current - 5

    @vacation.end_date = Date.current + 1
    assert_not @vacation.can_finish?, "cannot finish before the end date"

    @vacation.end_date = Date.current - 1
    assert @vacation.can_finish?, "can finish after the end date"

    @vacation.status = :planning
    assert_not @vacation.can_finish?, "must be on course first"
  end

  test "open-ended trips can be finished anytime while on course" do
    @vacation.status = :on_course
    @vacation.end_date = nil
    assert @vacation.can_finish?
  end

  test "can_revert_to_planning? only while on course" do
    @vacation.status = :planning
    assert_not @vacation.can_revert_to_planning?

    @vacation.status = :on_course
    assert @vacation.can_revert_to_planning?

    @vacation.status = :finished
    assert_not @vacation.can_revert_to_planning?
  end

  test "can_reopen? only when finished" do
    @vacation.status = :planning
    assert_not @vacation.can_reopen?
    @vacation.status = :on_course
    assert_not @vacation.can_reopen?
    @vacation.status = :finished
    assert @vacation.can_reopen?
  end

  test "editable? is false only when finished" do
    @vacation.status = :planning
    assert @vacation.editable?
    @vacation.status = :on_course
    assert @vacation.editable?
    @vacation.status = :finished
    assert_not @vacation.editable?
  end

  test "length_in_days uses the end date when present" do
    @vacation.start_date = Date.new(2026, 8, 1)
    @vacation.end_date = Date.new(2026, 8, 8)
    assert_equal 8, @vacation.length_in_days
  end

  test "length_in_days falls back to the event span when open-ended" do
    @vacation.start_date = Date.new(2026, 8, 1)
    @vacation.end_date = nil
    @vacation.save!
    @vacation.events.create!(name: "A", starts_at: Time.zone.local(2026, 8, 1, 10))
    @vacation.events.create!(name: "B", starts_at: Time.zone.local(2026, 8, 4, 10))
    assert_equal 4, @vacation.length_in_days
  end

  test "length_in_days is nil for open-ended trips without events" do
    @vacation.end_date = nil
    @vacation.save!
    assert_nil @vacation.length_in_days
  end
end
