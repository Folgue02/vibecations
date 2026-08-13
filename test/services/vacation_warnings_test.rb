require "test_helper"

class VacationWarningsTest < ActiveSupport::TestCase
  setup { @vacation = vacations(:beach) } # 2026-08-01 .. 2026-08-08

  test "a preplan trip surfaces no warnings, even with dates set and no stays" do
    # Locking in dates during preplan sets start/end but there are still no stays;
    # that must not raise the "nights with no stay" (or any) warning.
    @vacation.update!(status: :preplan)
    warnings = VacationWarnings.new(@vacation)
    assert_not warnings.any?
    assert_empty warnings.all
  end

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
    # Misalignment only happens after the place is narrowed (creation is blocked).
    outside = place.children.create!(name: "Outside", kind: :activity, vacation: @vacation,
                                     starts_at: Time.zone.local(2026, 8, 3, 12))
    outside.update_columns(starts_at: Time.zone.local(2026, 8, 6, 10))

    warnings = VacationWarnings.new(@vacation)
    assert(warnings.by_category[:schedule]&.any? { |w| w.message.include?("outside their place's dates") })
  end

  test "warns when an event or stay falls outside the trip's dates" do
    event = @vacation.events.create!(name: "Kickoff", kind: :activity,
                                     starts_at: Time.zone.local(2026, 8, 3, 10))
    event.update_columns(starts_at: Time.zone.local(2026, 7, 20, 10)) # before the trip begins

    stay = @vacation.stays.create!(name: "Hotel", start_date: @vacation.start_date, end_date: @vacation.end_date)
    stay.update_columns(end_date: Date.new(2026, 9, 1)) # past the trip's end

    dates = VacationWarnings.new(@vacation).by_category[:dates]
    assert dates.present?, "expected a :dates warning"
    assert(dates.any? { |w| w.message.include?("outside the trip's dates") })
    assert_match(/2 items fall/, dates.map(&:message).join)
  end

  test "no trip-dates warning when everything sits within the range" do
    @vacation.events.create!(name: "Kickoff", kind: :activity, starts_at: Time.zone.local(2026, 8, 3, 10))
    @vacation.stays.create!(name: "Hotel", start_date: @vacation.start_date, end_date: @vacation.end_date)
    assert_nil VacationWarnings.new(@vacation).by_category[:dates]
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
    @vacation.cost_lines.create!(category: :food, amount: 100)
    warnings = VacationWarnings.new(@vacation)
    assert(warnings.by_category[:budget]&.any? { |w| w.message.include?("over the budget") })
  end

  test "warns when the group's pledges fall short of the budget target" do
    @vacation.update!(budget: 500)
    @vacation.pledges.create!(user: @vacation.author, amount: 300)
    warnings = VacationWarnings.new(@vacation)
    assert(warnings.by_category[:funding]&.any? { |w| w.message.include?("short of") })
  end

  test "warns when the plan costs more than the group has pledged" do
    @vacation.cost_lines.create!(category: :food, amount: 400)
    @vacation.pledges.create!(user: @vacation.author, amount: 300)
    warnings = VacationWarnings.new(@vacation)
    assert(warnings.by_category[:funding]&.any? { |w| w.message.include?("more than the group has pledged") })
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
