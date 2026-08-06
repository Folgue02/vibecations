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

  test "warns when an activity falls outside its place's dates" do
    place = @vacation.events.create!(name: "Rome", kind: :place, all_day: true,
                                     starts_at: Date.new(2026, 8, 2), ends_at: Date.new(2026, 8, 4))
    place.children.create!(name: "Inside", kind: :activity, vacation: @vacation,
                           starts_at: Time.zone.local(2026, 8, 3, 10))
    place.children.create!(name: "Outside", kind: :activity, vacation: @vacation,
                           starts_at: Time.zone.local(2026, 8, 6, 10))
    warnings = VacationWarnings.new(@vacation)
    assert(warnings.by_category[:schedule]&.any? { |w| w.message.include?("outside their place's dates") })
  end

  test "no schedule warning when activities sit within their place" do
    place = @vacation.events.create!(name: "Rome", kind: :place, all_day: true,
                                     starts_at: Date.new(2026, 8, 2), ends_at: Date.new(2026, 8, 4))
    place.children.create!(name: "Inside", kind: :activity, vacation: @vacation,
                           starts_at: Time.zone.local(2026, 8, 3, 10))
    assert_nil VacationWarnings.new(@vacation).by_category[:schedule]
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

  test "warns when at least 65% of the trip's reactions are negative" do
    react(events(:snorkeling), @vacation.author, "boring")
    react(events(:snorkeling), users(:bob), "tiring")
    react(events(:old_town), @vacation.author, "overrated")
    react(events(:old_town), users(:bob), "fun") # 3 of 4 negative = 75%

    warnings = VacationWarnings.new(@vacation)
    assert(warnings.by_category[:reactions]&.any? { |w| w.message.include?("75% of reactions") })
  end

  test "no reactions warning below the floor of three reactions" do
    react(events(:snorkeling), @vacation.author, "boring")
    react(events(:snorkeling), users(:bob), "tiring") # 100% negative but only 2

    assert_nil VacationWarnings.new(@vacation).by_category[:reactions]
  end

  test "no reactions warning when negativity stays under 65%" do
    react(events(:snorkeling), @vacation.author, "boring")
    react(events(:snorkeling), users(:bob), "fun")
    react(events(:old_town), @vacation.author, "beautiful") # 1 of 3 negative = 33%

    assert_nil VacationWarnings.new(@vacation).by_category[:reactions]
  end

  private

  def react(event, user, reaction)
    event.reactions.create!(user: user, reaction: reaction)
  end
end
