require "test_helper"

class VacationWarningsTest < ActiveSupport::TestCase
  setup { @vacation = vacations(:beach) } # 2026-08-01 .. 2026-08-08

  test "warns about nights with no stay booked" do
    @vacation.stays.create!(name: "Hotel", start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 3))
    warnings = VacationWarnings.new(@vacation)
    assert(warnings.by_category[:stays]&.any? { |w| w.message.include?("no place to stay") })
  end

  test "no stay warning when the whole trip is covered" do
    @vacation.stays.create!(name: "Hotel", start_date: @vacation.start_date, end_date: @vacation.end_date)
    assert_nil VacationWarnings.new(@vacation).by_category[:stays]
  end

  test "warns when planned spending exceeds the budget" do
    @vacation.update!(budget: 10)
    @vacation.expenses.create!(name: "Food", amount: 100)
    warnings = VacationWarnings.new(@vacation)
    assert(warnings.by_category[:budget]&.any? { |w| w.message.include?("over the budget") })
  end

  test "no warnings when covered and under budget" do
    @vacation.stays.create!(name: "Hotel", start_date: @vacation.start_date, end_date: @vacation.end_date)
    @vacation.update!(budget: 100_000)
    assert_not VacationWarnings.new(@vacation).any?
  end
end
