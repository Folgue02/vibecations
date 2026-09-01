require "test_helper"

class EventNestingTest < ActiveSupport::TestCase
  setup do
    @vacation = vacations(:beach) # Aug 1–8
    @place = @vacation.events.create!(name: "Rome", kind: :place, all_day: true,
                                      starts_at: Date.new(2026, 8, 2), ends_at: Date.new(2026, 8, 4))
  end

  test "an activity can be grouped under a place" do
    activity = @vacation.events.build(name: "Colosseum", kind: :activity, parent: @place,
                                      starts_at: Time.zone.local(2026, 8, 2, 10))
    assert activity.valid?, activity.errors.full_messages.to_sentence
  end

  test "display_emoji falls back to a kind default when none is set" do
    assert_equal "🚩", @place.display_emoji
    activity = @vacation.events.build(kind: :activity)
    assert_equal "📍", activity.display_emoji
    activity.emoji = "🎟️"
    assert_equal "🎟️", activity.display_emoji
  end

  test "an activity can stand on its own, outside any place" do
    loose = @vacation.events.build(name: "Airport pickup", kind: :activity,
                                   starts_at: Time.zone.local(2026, 8, 2, 9))
    assert loose.valid?, loose.errors.full_messages.to_sentence
    assert_nil loose.parent_id
  end

  test "a place cannot be nested inside another place" do
    inner = @vacation.events.build(name: "Trastevere", kind: :place, parent: @place,
                                   all_day: true, starts_at: Date.new(2026, 8, 3))
    assert_not inner.valid?
    assert_includes inner.errors[:base].to_sentence, "can't be placed inside another place"
  end

  test "an activity cannot be grouped under another activity" do
    leaf = @vacation.events.create!(name: "Snorkeling", kind: :activity,
                                    starts_at: Time.zone.local(2026, 8, 2, 10))
    child = @vacation.events.build(name: "Rinse off", kind: :activity, parent: leaf,
                                   starts_at: Time.zone.local(2026, 8, 2, 11))
    assert_not child.valid?
    assert_includes child.errors[:base].to_sentence, "not under another activity"
  end

  test "a child must share the parent's vacation" do
    other = vacations(:mountains)
    stray = other.events.build(name: "Gelato", kind: :activity, parent: @place,
                               starts_at: Time.zone.local(2026, 8, 2, 15))
    assert_not stray.valid?
    assert_includes stray.errors[:base].to_sentence, "same trip"
  end

  test "deleting a place cascades to its activities" do
    @place.children.create!(name: "Colosseum", kind: :activity, vacation: @vacation,
                            starts_at: Time.zone.local(2026, 8, 2, 10))
    assert_difference -> { Event.count }, -2 do # the place plus its one activity
      @place.destroy
    end
  end

  test "an activity outside its place's dates is rejected on save" do
    activity = @vacation.events.build(name: "Late trip", kind: :activity, parent: @place,
                                      starts_at: Time.zone.local(2026, 8, 6, 10))
    assert_not activity.valid?
    assert(activity.errors[:base].any? { |m| m.include?("place's dates") })
  end

  test "misalignment is detected when a child falls outside the place's dates" do
    inside = @vacation.events.create!(name: "Colosseum", kind: :activity, parent: @place,
                                      starts_at: Time.zone.local(2026, 8, 3, 10))
    # A child can only fall out of range once the place is narrowed after the
    # fact (creation is blocked), so push it there directly.
    outside = @vacation.events.create!(name: "Late trip", kind: :activity, parent: @place,
                                       starts_at: Time.zone.local(2026, 8, 3, 12))
    outside.update_columns(starts_at: Time.zone.local(2026, 8, 6, 10))

    assert inside.within_parent_dates?
    assert_not outside.reload.within_parent_dates?
    assert outside.misaligned_with_parent?
  end

  # ---- A place that carries hours bounds its activities on the clock ---------

  test "an activity outside a timed place's hours is refused, and named as hours" do
    frankfurt = @vacation.events.create!(name: "Frankfurt", kind: :place,
                                         starts_at: Time.zone.local(2026, 8, 3, 9),
                                         ends_at: Time.zone.local(2026, 8, 3, 18))

    dinner = @vacation.events.build(name: "Dinner", kind: :activity, parent: frankfurt,
                                    starts_at: Time.zone.local(2026, 8, 3, 20))
    assert_not dinner.valid?
    assert_includes dinner.errors[:base].to_sentence, "place's hours (09:00 – 18:00)"

    # Only the start is measured: running past the place's end is ordinary and
    # deliberately tolerated, with no warning.
    museum = @vacation.events.build(name: "Museum", kind: :activity, parent: frankfurt,
                                    starts_at: Time.zone.local(2026, 8, 3, 10),
                                    ends_at: Time.zone.local(2026, 8, 3, 19))
    assert museum.valid?, museum.errors.full_messages.to_sentence
    assert_not museum.misaligned_with_parent?

    lunch = @vacation.events.create!(name: "Lunch", kind: :activity, parent: frankfurt,
                                     starts_at: Time.zone.local(2026, 8, 3, 13),
                                     ends_at: Time.zone.local(2026, 8, 3, 14))
    assert_not lunch.misaligned_with_parent?
    assert_equal "hours", lunch.parent_window_unit
  end

  test "an all-day activity under a timed place is measured in days, not hours" do
    frankfurt = @vacation.events.create!(name: "Frankfurt", kind: :place,
                                         starts_at: Time.zone.local(2026, 8, 3, 9),
                                         ends_at: Time.zone.local(2026, 8, 3, 18))
    # Midnight is outside 09:00–18:00, but a timeless activity never claimed a time.
    free_day = @vacation.events.build(name: "Wander around", kind: :activity, all_day: true,
                                      parent: frankfurt, starts_at: Date.new(2026, 8, 3))
    assert free_day.valid?, free_day.errors.full_messages.to_sentence
    assert_equal "dates", free_day.parent_window_unit
  end

  test "narrowing a place's hours leaves its activities misaligned, not invalid" do
    frankfurt = @vacation.events.create!(name: "Frankfurt", kind: :place,
                                         starts_at: Time.zone.local(2026, 8, 3, 9),
                                         ends_at: Time.zone.local(2026, 8, 3, 18))
    late = @vacation.events.create!(name: "Late lunch", kind: :activity, parent: frankfurt,
                                    starts_at: Time.zone.local(2026, 8, 3, 16))

    frankfurt.update!(start_on: "2026-08-03", start_time: "09:00",
                      end_on: "2026-08-03", end_time: "15:00")

    assert_predicate late.reload, :misaligned_with_parent?
    assert_includes VacationWarnings.new(@vacation).all.map(&:message).join(" "), "outside their place's range"
  end
end
