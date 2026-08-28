require "application_system_test_case"

class EventDateBoundsTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach) # Aug 1–8, author alice, guide bob
    @rome = @beach.events.create!(name: "Rome", kind: :place, all_day: true,
                                  starts_at: Date.new(2026, 8, 2), ends_at: Date.new(2026, 8, 4))
    sign_in_as users(:bob)
  end

  test "activity scheduling inputs clamp to the trip, then to the chosen place, live" do
    visit new_vacation_event_path(@beach, kind: "activity")

    # Not in a place → clamps to the trip's range (Aug 1–8).
    assert_selector "input[name='event[start_at_local]'][min='2026-08-01T00:00'][max='2026-08-08T23:59']"

    # Choosing Rome (Aug 2–4) re-clamps the pickers to the place, without reload.
    select "Rome", from: "Part of a place (optional)"
    assert_selector "input[name='event[start_at_local]'][min='2026-08-02T00:00'][max='2026-08-04T23:59']"

    # Back to no place → back to the trip's range.
    select "— Not in a place —", from: "Part of a place (optional)"
    assert_selector "input[name='event[start_at_local]'][min='2026-08-01T00:00'][max='2026-08-08T23:59']"
  end

  # A place moving under its activities is the ordinary case — someone shifts the
  # day by one and every child is suddenly "outside the dates for this place".
  # Repairing that must be possible, and it was not: the start's max was derived
  # from the *end's* value, so a stale end left behind by the move gave the start
  # min=the new day, max=the old one. An empty range, which a native date picker
  # expresses as silently refusing every date you try.
  test "an activity whose place moved can still be moved back onto it" do
    activity = @beach.events.create!(name: "Forum tour", kind: :activity, parent: @rome,
                                     created_by: @beach.author,
                                     starts_at: Time.zone.parse("2026-08-02 10:00"),
                                     ends_at: Time.zone.parse("2026-08-02 13:00"))
    # The place shifts a day later; the activity keeps its old times.
    @rome.update!(starts_at: Date.new(2026, 8, 3), ends_at: Date.new(2026, 8, 3))
    assert_predicate activity.reload, :misaligned_with_parent?

    visit edit_event_path(activity)
    assert_selector "dialog[open]"

    start_input = find("input[name='event[start_at_local]']")
    assert_operator start_input[:min], :<=, start_input[:max],
                    "the start picker was given an empty range, so no date can be chosen"

    # And the repair goes through: native pickers ignore typed values in headless
    # Chrome, so set both ends the way date_range_bounds_test does.
    set_datetime("event[start_at_local]", "2026-08-03T10:00")
    set_datetime("event[end_at_local]", "2026-08-03T13:00")
    within("dialog[open]") { click_button "Save activity" }
    assert_no_selector "dialog[open]"

    activity.reload
    assert_equal Time.zone.parse("2026-08-03 10:00"), activity.starts_at
    assert_not activity.misaligned_with_parent?, "the activity should sit inside its place again"
  end

  # Same root cause, reported as "toggling the switches doesn't help either": the
  # ordering constraint was applied from an end input that was no longer in play.
  test "choosing No end frees the start from an end that is no longer in play" do
    activity = @beach.events.create!(name: "Forum tour", kind: :activity, parent: @rome,
                                     created_by: @beach.author,
                                     starts_at: Time.zone.parse("2026-08-02 10:00"),
                                     ends_at: Time.zone.parse("2026-08-02 13:00"))
    @rome.update!(starts_at: Date.new(2026, 8, 3), ends_at: Date.new(2026, 8, 3))

    visit edit_event_path(activity)
    assert_selector "dialog[open]"
    select "No end", from: "Ends"

    start_input = find("input[name='event[start_at_local]']")
    assert_equal "2026-08-03T00:00", start_input[:min]
    assert_equal "2026-08-03T23:59", start_input[:max]
  end

  private

  # Native date/time inputs ignore typed ISO values in headless Chrome.
  def set_datetime(name, value)
    page.execute_script(<<~JS, name, value)
      const el = document.querySelector(`[name="${arguments[0]}"]`)
      el.value = arguments[1]
      el.dispatchEvent(new Event("input", { bubbles: true }))
      el.dispatchEvent(new Event("change", { bubbles: true }))
    JS
  end
end
