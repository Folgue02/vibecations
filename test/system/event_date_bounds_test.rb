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

    # Not in a place → clamps to the trip's range (Aug 1–8). Only the *date*
    # carries the window; a time of day is never out of range.
    assert_selector "input[name='event[start_on]'][min='2026-08-01'][max='2026-08-08']"

    # Choosing Rome (Aug 2–4) re-clamps the pickers to the place, without reload.
    select "Rome", from: "Part of a place (optional)"
    assert_selector "input[name='event[start_on]'][min='2026-08-02'][max='2026-08-04']"

    # Back to no place → back to the trip's range.
    select "— Not in a place —", from: "Part of a place (optional)"
    assert_selector "input[name='event[start_on]'][min='2026-08-01'][max='2026-08-08']"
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

    start_input = find("input[name='event[start_on]']")
    assert_operator start_input[:min], :<=, start_input[:max],
                    "the start picker was given an empty range, so no date can be chosen"

    # And the repair goes through: native pickers ignore typed values in headless
    # Chrome, so set the fields the way date_range_bounds_test does.
    set_value "input[name='event[start_on]']", "2026-08-03"
    set_value "input[name='event[start_time]']", "10:00"
    set_value "input[name='event[end_time]']", "13:00"
    within("dialog[open]") { click_button "Save activity" }
    assert_no_selector "dialog[open]"

    activity.reload
    assert_equal Time.zone.parse("2026-08-03 10:00"), activity.starts_at
    assert_not activity.misaligned_with_parent?, "the activity should sit inside its place again"
  end

  # The other half of the same report: "toggling the switches doesn't help
  # either". Both halves are structural now — the start's window comes only from
  # the place, and the end is a plain time that cannot narrow anything.
  test "a stale end cannot narrow the start's window" do
    activity = @beach.events.create!(name: "Forum tour", kind: :activity, parent: @rome,
                                     created_by: @beach.author,
                                     starts_at: Time.zone.parse("2026-08-02 10:00"),
                                     ends_at: Time.zone.parse("2026-08-02 13:00"))
    @rome.update!(starts_at: Date.new(2026, 8, 3), ends_at: Date.new(2026, 8, 3))

    visit edit_event_path(activity)
    assert_selector "dialog[open]"

    start_input = find("input[name='event[start_on]']")
    assert_equal "2026-08-03", start_input[:min]
    assert_equal "2026-08-03", start_input[:max]
    # The end is a time of day: it has no date to disagree with the place about.
    assert_no_selector "input[name='event[end_at_local]']"
    assert_equal "13:00", find("input[name='event[end_time]']").value
  end

  # The switch is gone: the *time* decides. These are the four states the form
  # can now be in, which is two fewer than the six the switch allowed.
  test "no time means one whole day, and an end has nothing to add" do
    visit new_vacation_event_path(@beach, kind: "activity")
    fill_in "Name", with: "Beach day"
    set_value "input[name='event[start_on]']", "2026-08-03"

    assert_no_selector "input[name='event[all_day]']", visible: :all
    assert_no_selector "input[name='event[end_time]']" # nothing to say about an end
    within("dialog[open]") { click_button "Add activity" }
    assert_no_selector "dialog[open]"

    event = @beach.events.find_by(name: "Beach day")
    assert_predicate event, :all_day?
    assert_nil event.ends_at
    assert_equal Date.new(2026, 8, 3), event.starts_at.to_date
  end

  test "a time makes it a moment, and the end field appears with it" do
    visit new_vacation_event_path(@beach, kind: "activity")
    fill_in "Name", with: "Snorkelling"
    set_value "input[name='event[start_on]']", "2026-08-03"
    assert_no_selector "input[name='event[end_time]']"

    set_value "input[name='event[start_time]']", "10:00"
    assert_selector "input[name='event[end_time]']"

    set_value "input[name='event[end_time]']", "13:00"
    within("dialog[open]") { click_button "Add activity" }
    assert_no_selector "dialog[open]"

    event = @beach.events.find_by(name: "Snorkelling")
    assert_not event.all_day?
    assert_equal Time.zone.parse("2026-08-03 13:00"), event.ends_at
  end

  test "clearing the time turns a timed activity back into a whole day" do
    activity = @beach.events.create!(name: "Snorkelling", kind: :activity, parent: @rome,
                                     created_by: @beach.author,
                                     starts_at: Time.zone.parse("2026-08-03 10:00"),
                                     ends_at: Time.zone.parse("2026-08-03 13:00"))
    visit edit_event_path(activity)
    assert_selector "dialog[open]"
    # It opens as what it is: a day, a time, and an end.
    assert_equal "2026-08-03", find("input[name='event[start_on]']").value
    assert_equal "10:00", find("input[name='event[start_time]']").value

    set_value "input[name='event[start_time]']", ""
    assert_no_selector "input[name='event[end_time]']"
    within("dialog[open]") { click_button "Save activity" }
    assert_no_selector "dialog[open]"

    activity.reload
    assert_predicate activity, :all_day?
    assert_nil activity.ends_at, "the end went with the time it depended on"
  end

  # No second date field: an end that isn't after the start is the next day.
  test "an end can still cross midnight" do
    visit new_vacation_event_path(@beach, kind: "activity")
    fill_in "Name", with: "Night ferry"
    set_value "input[name='event[start_on]']", "2026-08-03"
    set_value "input[name='event[start_time]']", "22:00"
    set_value "input[name='event[end_time]']", "01:00"
    within("dialog[open]") { click_button "Add activity" }
    assert_no_selector "dialog[open]"

    assert_equal Time.zone.parse("2026-08-04 01:00"), @beach.events.find_by(name: "Night ferry").ends_at
  end

  private

  def set_value(selector, value)
    page.execute_script(<<~JS, selector, value)
      const el = document.querySelector(arguments[0])
      el.value = arguments[1]
      el.dispatchEvent(new Event("input", { bubbles: true }))
      el.dispatchEvent(new Event("change", { bubbles: true }))
    JS
  end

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
