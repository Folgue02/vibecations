require "test_helper"

class StayTest < ActiveSupport::TestCase
  setup { @vacation = vacations(:beach) } # runs 2026-08-01 .. 2026-08-08

  test "nights and per-night total" do
    stay = @vacation.stays.build(name: "Hotel", start_date: Date.new(2026, 8, 1),
                                 end_date: Date.new(2026, 8, 4), price: 100, per_day: true)
    assert_equal 3, stay.nights
    assert_equal 300, stay.total_cost
  end

  test "full-price total ignores nights" do
    stay = @vacation.stays.build(name: "Hotel", start_date: Date.new(2026, 8, 1),
                                 end_date: Date.new(2026, 8, 4), price: 250, per_day: false)
    assert_equal 250, stay.total_cost
  end

  test "requires a name and dates" do
    assert_not @vacation.stays.build.valid?
  end

  test "rejects an end before the start" do
    stay = @vacation.stays.build(name: "X", start_date: Date.new(2026, 8, 4), end_date: Date.new(2026, 8, 2))
    assert_not stay.valid?
  end

  test "must fall within the vacation dates" do
    stay = @vacation.stays.build(name: "X", start_date: Date.new(2026, 7, 30), end_date: Date.new(2026, 8, 2))
    assert_not stay.valid?
    assert(stay.errors[:base].any? { |m| m.include?("before the vacation") })
  end
end
