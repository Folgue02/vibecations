require "application_system_test_case"

class EventDateBoundsTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach) # Aug 1–8, author alice, guide bob
    @rome = @beach.events.create!(name: "Rome", kind: :place, all_day: true,
                                  starts_at: Date.new(2026, 8, 2), ends_at: Date.new(2026, 8, 4))
    sign_in_as users(:bob)
  end

  # The "Part of a place" field is a listbox, not a <select> — drive it the way a
  # reader does.
  def choose_place(name)
    find(".place-select-btn").click
    find(".place-select-option", text: name, match: :first).click
  end

  test "activity scheduling inputs clamp to the trip, then to the chosen place, live" do
    visit new_vacation_event_path(@beach, kind: "activity")

    # Not in a place → clamps to the trip's range (Aug 1–8). Only the *date*
    # carries the window; a time of day is never out of range.
    assert_selector "input[name='event[start_on]'][min='2026-08-01'][max='2026-08-08']"

    # Choosing Rome (Aug 2–4) re-clamps the pickers to the place, without reload.
    choose_place("Rome")
    assert_selector "input[name='event[start_on]'][min='2026-08-02'][max='2026-08-04']"

    # Back to no place → back to the trip's range.
    choose_place("— Not in a place —")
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

  # A place is usually a whole day, but it can carry times — and that is what
  # makes the day read correctly: without one it starts at midnight, so
  # everything that day sorts beneath it and looks like it happened inside it.
  test "a place can carry times, and then sorts among the day's activities" do
    visit new_vacation_event_path(@beach, kind: "place")
    fill_in "Name", with: "Frankfurt"
    set_value "input[name='event[start_on]']", "2026-08-03"
    set_value "input[name='event[start_time]']", "09:00"
    set_value "input[name='event[end_on]']", "2026-08-03"
    set_value "input[name='event[end_time]']", "18:00"
    within("dialog[open]") { click_button "Add place" }
    assert_no_selector "dialog[open]"

    place = @beach.events.find_by(name: "Frankfurt")
    assert_not place.all_day?
    assert_equal Time.zone.parse("2026-08-03 09:00"), place.starts_at
    assert_equal Time.zone.parse("2026-08-03 18:00"), place.ends_at

    # Breakfast before it, dinner after — the whole point.
    breakfast = @beach.events.create!(name: "Breakfast", kind: :activity, status: :confirmed,
      created_by: @beach.author, starts_at: Time.zone.parse("2026-08-03 08:00"))
    dinner = @beach.events.create!(name: "Dinner", kind: :activity, status: :confirmed,
      created_by: @beach.author, starts_at: Time.zone.parse("2026-08-03 20:00"))

    visit vacation_path(@beach, tab: "events")
    order = all(".app-card").map(&:text).join(" | ")
    assert_operator order.index("Breakfast"), :<, order.index("Frankfurt")
    assert_operator order.index("Frankfurt"), :<, order.index("Dinner")
    assert breakfast.persisted? && dinner.persisted?
  end

  test "a place with no time is still a plain date range" do
    visit new_vacation_event_path(@beach, kind: "place")
    fill_in "Name", with: "Lisbon"
    set_value "input[name='event[start_on]']", "2026-08-02"
    set_value "input[name='event[end_on]']", "2026-08-04"
    within("dialog[open]") { click_button "Add place" }
    assert_no_selector "dialog[open]"

    place = @beach.events.find_by(name: "Lisbon")
    assert_predicate place, :all_day?
    assert_equal 3, place.day_span
  end

  # The dates alone can't catch a same-day place that ends before it starts, and
  # being told so only after a round trip is the whole complaint.
  test "a backwards place is refused in the form, without a round trip" do
    visit new_vacation_event_path(@beach, kind: "place")
    fill_in "Name", with: "Frankfurt"
    set_value "input[name='event[start_on]']", "2026-08-03"
    set_value "input[name='event[start_time]']", "18:00"
    set_value "input[name='event[end_on]']", "2026-08-03"
    set_value "input[name='event[end_time]']", "09:00"

    assert_equal "This place would end before it starts.",
      page.evaluate_script("document.querySelector(\"input[name='event[end_time]']\").validationMessage")

    within("dialog[open]") { click_button "Add place" }
    assert_selector "dialog[open]", wait: 2 # the form never submitted
    assert_nil @beach.events.find_by(name: "Frankfurt")

    # Putting the clock the right way round clears it, and the place saves.
    set_value "input[name='event[end_time]']", "20:00"
    assert_equal "", page.evaluate_script("document.querySelector(\"input[name='event[end_time]']\").validationMessage")
    within("dialog[open]") { click_button "Add place" }
    assert_no_selector "dialog[open]"
    assert_equal Time.zone.parse("2026-08-03 20:00"), @beach.events.find_by(name: "Frankfurt").ends_at
  end

  # A place with hours bounds the clock as well as the calendar, so the form says
  # so before the server has to.
  test "choosing a timed place clamps the activity's times to its hours" do
    frankfurt = @beach.events.create!(name: "Frankfurt", kind: :place, created_by: @beach.author,
                                      starts_at: Time.zone.parse("2026-08-03 09:00"),
                                      ends_at: Time.zone.parse("2026-08-03 18:00"))

    visit new_vacation_event_path(@beach, kind: "activity")
    assert_no_selector "input[name='event[start_time]'][min]"

    choose_place(frankfurt.name)
    assert_selector "input[name='event[start_on]'][min='2026-08-03'][max='2026-08-03']"
    assert_selector "input[name='event[start_time]'][min='09:00'][max='18:00']"
    # The end is deliberately unbounded — an activity may run past its place.
    assert_no_selector "input[name='event[end_time]'][max]", visible: :all

    # Rome has no hours, so nothing may be left behind on the time fields — a
    # stale bound is a picker that refuses everything.
    choose_place("Rome")
    assert_no_selector "input[name='event[start_time]'][min]"
    assert_no_selector "input[name='event[end_time]'][max]", visible: :all
  end

  test "an activity outside its place's hours carries the badge" do
    frankfurt = @beach.events.create!(name: "Frankfurt", kind: :place, created_by: @beach.author,
                                      starts_at: Time.zone.parse("2026-08-03 09:00"),
                                      ends_at: Time.zone.parse("2026-08-03 18:00"))
    late = @beach.events.create!(name: "Late lunch", kind: :activity, parent: frankfurt,
                                 created_by: @beach.author,
                                 starts_at: Time.zone.parse("2026-08-03 16:00"))
    frankfurt.update!(start_on: "2026-08-03", start_time: "09:00",
                      end_on: "2026-08-03", end_time: "15:00")
    assert_predicate late.reload, :misaligned_with_parent?

    visit vacation_path(@beach, tab: "events")
    assert_text "Outside Frankfurt's hours"
  end

  # ---- The "Part of a place" listbox ----------------------------------------

  test "the place listbox shows each place's emoji, name and dates, and picks one" do
    frankfurt = @beach.events.create!(name: "Frankfurt", kind: :place, emoji: "🏙️",
                                      created_by: @beach.author,
                                      starts_at: Time.zone.parse("2026-08-03 09:00"),
                                      ends_at: Time.zone.parse("2026-08-03 18:00"))

    visit new_vacation_event_path(@beach, kind: "activity")
    assert_selector ".place-select-name", text: "— Not in a place —"
    assert_no_selector ".place-select-list", visible: true

    find(".place-select-btn").click
    rome = find(".place-select-option", text: "Rome")
    assert_equal "Aug 2 – Aug 4 · 3 days", rome.find(".place-select-when").text
    timed = find(".place-select-option", text: frankfurt.name)
    assert_equal "Aug 3 · 09:00 – 18:00", timed.find(".place-select-when").text
    assert_equal "🏙️", timed.find(".place-select-tile").text

    timed.click
    assert_no_selector ".place-select-list", visible: true
    within(".place-select-btn") do
      assert_text frankfurt.name
      assert_text "Aug 3 · 09:00 – 18:00"
    end

    fill_in "Name", with: "Museum"
    set_value "input[name='event[start_on]']", "2026-08-03"
    set_value "input[name='event[start_time]']", "10:00"
    within("dialog[open]") { click_button "Add activity" }
    assert_no_selector "dialog[open]"
    assert_equal frankfurt, @beach.events.find_by(name: "Museum").parent
  end

  test "the place listbox is driven by the keyboard, and closes on Escape" do
    visit new_vacation_event_path(@beach, kind: "activity")
    button = find(".place-select-btn")
    button.click # opens, focus on the button with the selected row active

    button.send_keys(:arrow_down)
    assert_selector ".place-select-option[data-focused]", text: "Rome"
    button.send_keys(:enter)
    assert_no_selector ".place-select-list", visible: true
    assert_equal @rome.id.to_s, find("input[name='event[parent_id]']", visible: :all).value

    # Escape leaves the choice alone and hands focus back to the field.
    button.send_keys(:arrow_down)
    button.send_keys(:escape)
    assert_no_selector ".place-select-list", visible: true
    assert_equal @rome.id.to_s, find("input[name='event[parent_id]']", visible: :all).value
    assert_equal "place-select-new-button", page.evaluate_script("document.activeElement.id")
  end

  test "a trip with no places shows the field disabled rather than hiding it" do
    @beach.events.where(kind: :place).destroy_all
    visit new_vacation_event_path(@beach, kind: "activity")

    assert_selector ".place-select.is-disabled"
    assert_selector ".place-select-btn[disabled]"
    assert_text "No places in this trip yet"
  end
end
