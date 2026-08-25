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

  test "cost totals, over-budget and per-person split" do
    @vacation.save!
    @vacation.memberships.create!(user: @bob, status: :accepted) # 2 people total
    @vacation.update!(budget: 500)
    @vacation.events.create!(name: "Museum").cost_lines.create!(category: :tickets, amount: 100)
    @vacation.stays.create!(name: "Hotel", start_date: @vacation.start_date,
                            end_date: @vacation.start_date + 2, price: 150, per_day: false)
    @vacation.cost_lines.create!(category: :food, amount: 300) # general, not tied to an event

    assert_equal 550, @vacation.cost # 100 (event) + 150 (stay) + 300 (general)
    assert @vacation.over_budget?
    assert_equal(-50, @vacation.budget_remaining)
    assert_equal 275, @vacation.per_person_share # 550 / 2
  end

  test "cost lines on suggested events, and suggested stays, are excluded from totals" do
    @vacation.save!
    @vacation.events.create!(name: "Confirmed").cost_lines.create!(category: :misc, amount: 100)
    suggested = @vacation.events.create!(name: "Idea", status: :suggested, suggested_by: @bob)
    suggested.cost_lines.create!(category: :misc, amount: 999)
    @vacation.stays.create!(name: "Booked", start_date: @vacation.start_date,
                            end_date: @vacation.start_date + 1, price: 50, per_day: false)
    @vacation.stays.create!(name: "Maybe", start_date: @vacation.start_date,
                            end_date: @vacation.start_date + 1, price: 500, per_day: false,
                            status: :suggested, suggested_by: @bob)

    assert_equal 150, @vacation.cost # only the confirmed 100 + 50, not the suggestions
  end

  test "funds sum the members' pledges" do
    @vacation.save!
    @vacation.memberships.create!(user: @bob, status: :accepted)
    @vacation.pledges.create!(user: @alice, amount: 200)
    @vacation.pledges.create!(user: @bob, amount: 150)
    assert_equal 350, @vacation.funds
  end

  test "underfunded only when a budget is set and pledges fall short" do
    @vacation.save!
    assert_not @vacation.underfunded? # no budget, no pledges

    @vacation.update!(budget: 500)
    assert_not @vacation.underfunded? # budget set but nobody has pledged yet

    @vacation.pledges.create!(user: @alice, amount: 300)
    assert @vacation.underfunded? # 300 pledged < 500 target

    @vacation.pledges.create!(user: @bob, amount: 250)
    assert_not @vacation.underfunded? # 550 pledged >= 500
  end

  test "lock settings gate itinerary and finances editability on-course" do
    @vacation.save!
    @vacation.update!(status: :on_course) # defaults: lock_finances true, lock_itinerary false
    assert_not @vacation.finances_editable? # finances locked on-course by default
    assert @vacation.itinerary_editable?    # itinerary left open by default

    @vacation.update!(lock_finances_when_started: false, lock_itinerary_when_started: true)
    assert @vacation.finances_editable?
    assert_not @vacation.itinerary_editable?

    @vacation.update!(status: :finished)
    assert_not @vacation.finances_editable? # finished is always read-only
    assert_not @vacation.itinerary_editable?
  end

  test "travel_editable? follows the phase and the lock setting" do
    @vacation.save!
    assert @vacation.travel_editable? # planning

    @vacation.update!(status: :preplan)
    assert_not @vacation.travel_editable? # no dates yet

    @vacation.update!(status: :on_course, lock_travel_when_started: false)
    assert @vacation.travel_editable?

    @vacation.update!(lock_travel_when_started: true)
    assert_not @vacation.travel_editable? # locked on course

    @vacation.update!(status: :finished)
    assert_not @vacation.travel_editable? # finished is read-only
  end

  test "can_add_content? needs suggestions enabled for non-managers" do
    @vacation.save!
    carol = users(:carol)
    @vacation.memberships.create!(user: carol, role: :tourist, status: :accepted)
    assert @vacation.can_add_content?(carol) # allow_suggestions true by default

    @vacation.update!(allow_suggestions: false)
    assert_not @vacation.can_add_content?(carol) # tourist blocked
    assert @vacation.can_add_content?(@alice)    # a manager still adds directly
  end

  test "manages_finances? covers author and guide, and stays true in preplan" do
    @vacation.save!
    @vacation.memberships.create!(user: @bob, role: :guide, status: :accepted)
    carol = users(:carol)
    @vacation.memberships.create!(user: carol, role: :tourist, status: :accepted)

    assert @vacation.manages_finances?(@alice)
    assert @vacation.manages_finances?(@bob)
    assert_not @vacation.manages_finances?(carol)

    @vacation.update!(status: :preplan)
    assert @vacation.manages_finances?(@alice)   # budget can be set in preplan
    assert_not @vacation.manages_events?(@alice) # ...but itinerary management can't
  end

  test "general costs are open to everyone, but a line is only its author's to change" do
    @vacation.save!
    @vacation.memberships.create!(user: @bob, role: :guide, status: :accepted)
    carol = users(:carol)
    @vacation.memberships.create!(user: carol, role: :tourist, status: :accepted)
    # Unlike an event suggestion, a tourist's general cost needs nobody's blessing.
    assert @vacation.can_add_general_cost?(carol)
    assert @vacation.can_add_general_cost?(@alice)

    hers = @vacation.cost_lines.create!(category: :shopping, amount: 40, created_by: carol)
    assert @vacation.can_edit_general_cost?(carol, hers)   # her own
    assert @vacation.can_edit_general_cost?(@bob, hers)    # a guide manages finances
    assert @vacation.can_edit_general_cost?(@alice, hers)  # so does the author

    his = @vacation.cost_lines.create!(category: :misc, amount: 10, created_by: @bob)
    assert_not @vacation.can_edit_general_cost?(carol, his) # not hers to rewrite

    # A line nobody owns (they predate the column) is a manager's to fix.
    orphan = @vacation.cost_lines.create!(category: :misc, amount: 5)
    assert_not @vacation.can_edit_general_cost?(carol, orphan)
    assert @vacation.can_edit_general_cost?(@alice, orphan)

    # Fetched fresh: Vacation#role_of memoises, and reload doesn't clear that.
    @vacation.memberships.find_by(user: carol).destroy
    assert_not Vacation.find(@vacation.id).can_add_general_cost?(carol)
  end

  test "general costs follow finances_editable?, not the itinerary" do
    @vacation.save!
    carol = users(:carol)
    @vacation.memberships.create!(user: carol, role: :tourist, status: :accepted)
    line = @vacation.cost_lines.create!(category: :misc, amount: 10, created_by: carol)

    # Preplan has no itinerary at all, which is exactly where "we already bought
    # the supplies" lands.
    @vacation.update!(status: :preplan)
    assert @vacation.can_add_general_cost?(carol)
    assert @vacation.can_edit_general_cost?(carol, line)

    @vacation.update!(status: :finished)
    assert_not @vacation.can_add_general_cost?(carol)
    assert_not @vacation.can_edit_general_cost?(carol, line)
  end

  test "cost_over_funds when the plan costs more than pledged" do
    @vacation.save!
    @vacation.cost_lines.create!(category: :food, amount: 400)
    assert_not @vacation.cost_over_funds? # nothing pledged yet, so no comparison

    @vacation.pledges.create!(user: @alice, amount: 300)
    assert @vacation.cost_over_funds? # 400 cost > 300 pledged

    @vacation.pledges.create!(user: @bob, amount: 200)
    assert_not @vacation.cost_over_funds? # 400 cost <= 500 pledged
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

  test "can_start? whenever the trip is in planning (early starts allowed)" do
    @vacation.start_date = Date.current + 3
    assert @vacation.can_start?, "the author may start before the start date"

    @vacation.start_date = Date.current
    assert @vacation.can_start?

    @vacation.status = :on_course
    assert_not @vacation.can_start?, "already started"
  end

  test "can_finish? whenever the trip is on course (early finishes allowed)" do
    @vacation.status = :on_course
    @vacation.start_date = Date.current - 5
    @vacation.end_date = Date.current + 1
    assert @vacation.can_finish?, "the author may finish before the end date"

    @vacation.status = :planning
    assert_not @vacation.can_finish?, "must be on course first"
  end

  test "start_due? flags a planning trip whose start date has arrived" do
    @vacation.start_date = Date.current + 3
    assert_not @vacation.start_due?, "not due before the start date"

    @vacation.start_date = Date.current
    assert @vacation.start_due?, "due once the start date arrives"

    @vacation.status = :on_course
    assert_not @vacation.start_due?, "only relevant while planning"
  end

  test "finish_due? flags an on-course trip whose end date has passed" do
    @vacation.status = :on_course
    @vacation.start_date = Date.current - 5

    @vacation.end_date = Date.current + 1
    assert_not @vacation.finish_due?, "not due before the end date"

    @vacation.end_date = Date.current - 1
    assert @vacation.finish_due?, "due once the end date passes"
  end

  test "finish_due? is never true for open-ended trips" do
    @vacation.status = :on_course
    @vacation.end_date = nil
    assert_not @vacation.finish_due?
    assert @vacation.can_finish?, "but they can still be finished anytime"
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
