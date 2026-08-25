require "test_helper"

class CostLineTest < ActiveSupport::TestCase
  setup do
    @vacation = vacations(:beach)
  end

  test "amount cannot be negative" do
    line = CostLine.new(costable: @vacation, category: :food, amount: -1)
    assert_not line.valid?
    assert_includes line.errors[:amount], "must be greater than or equal to 0"
  end

  test "belongs to its costable polymorphically" do
    event = @vacation.events.create!(name: "Museum", kind: :activity)
    line = event.cost_lines.create!(category: :tickets, amount: 10)
    assert_equal event, line.costable

    vac_line = @vacation.cost_lines.create!(category: :misc, amount: 5, label: "Gifts")
    assert_equal @vacation, vac_line.costable
  end

  test "a vacation's own line is general; an event's is not" do
    event = @vacation.events.create!(name: "Museum", kind: :activity)
    assert_predicate @vacation.cost_lines.create!(category: :misc, amount: 5), :general?
    assert_not event.cost_lines.create!(category: :tickets, amount: 10).general?
  end

  test "category is an enum with the builtin set" do
    assert_equal %w[transport food drinks lodging tickets shopping misc], CostLine.categories.keys
  end
end
