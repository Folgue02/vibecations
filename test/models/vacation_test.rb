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
    @vacation.members << @bob

    assert @vacation.participant?(@alice)
    assert @vacation.participant?(@bob)
    assert_not @vacation.participant?(users(:carol))
    assert_not @vacation.participant?(nil)
  end
end
