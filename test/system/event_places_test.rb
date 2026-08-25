require "application_system_test_case"

class EventPlacesTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach) # Aug 1–8, author alice, guide bob
    @rome = @beach.events.create!(name: "Rome", kind: :place, all_day: true,
                                  starts_at: Date.new(2026, 8, 2), ends_at: Date.new(2026, 8, 4))
    @rome.children.create!(name: "Colosseum", kind: :activity, vacation: @beach,
                           starts_at: Time.zone.local(2026, 8, 2, 10))
    # Loose activity, not in any place.
    @beach.events.create!(name: "Airport pickup", kind: :activity,
                          starts_at: Time.zone.local(2026, 8, 1, 9))
    sign_in_as users(:bob)
  end

  test "places expand into segments with loose activities interleaved, no unplaced bucket" do
    visit vacation_path(@beach)
    click_button "Events"

    assert_text "Rome"                  # segment card
    assert_text "Colosseum"             # nested activity
    assert_text "Airport pickup"        # loose activity, shown in the same timeline
    assert_no_text(/not in a place/i)   # loose activities aren't segregated
    # A segment offers adding an activity straight into it.
    assert_link "Add activity"
  end

  test "a place card collapses to hide and show its activities" do
    visit vacation_path(@beach)
    click_button "Events"
    assert_text "Colosseum" # expanded by default

    # The place card's own toggle (distinct from the day dropdown's toggle).
    within "#place-#{@rome.id}" do
      find("button[aria-label='Show or hide activities']").click
    end
    assert_no_text "Colosseum" # collapsed
  end

  test "a day dropdown collapses to hide that day's items" do
    visit vacation_path(@beach)
    click_button "Events"
    assert_text "Airport pickup" # Aug 1 loose activity, day expanded by default

    # Collapse the Aug 1 day; its items hide, other days are untouched.
    find("[aria-label='Show or hide this day']", text: "Aug 1").click
    assert_no_text "Airport pickup"
    assert_text "Rome" # Aug 2 still expanded
  end

  test "Collapse all and Expand all drive every day dropdown" do
    visit vacation_path(@beach)
    click_button "Events"
    assert_text "Airport pickup"
    assert_text "Rome"

    find("button[aria-label='Collapse all days']").click
    assert_no_text "Airport pickup"
    assert_no_text "Rome"

    find("button[aria-label='Expand all days']").click
    assert_text "Airport pickup"
    assert_text "Rome"
  end

  test "an activity outside its place's dates is flagged on its card" do
    # Creating one out of range is blocked, so add it in range then push it out
    # (as happens when the place's own dates are later narrowed).
    late = @rome.children.create!(name: "Late trip", kind: :activity, vacation: @beach,
                                  starts_at: Time.zone.local(2026, 8, 3, 10))
    late.update_columns(starts_at: Time.zone.local(2026, 8, 6, 10)) # now outside Aug 2–4
    visit vacation_path(@beach)
    click_button "Events"
    assert_text "Outside Rome's dates" # per-card badge
  end
  test "any emoji can be typed, not only the eighteen on the palette" do
    sign_in_as users(:alice)
    visit new_vacation_event_path(vacations(:beach), kind: "activity")
    assert_selector "dialog[open]"

    fill_in "Name", with: "Seal watching"
    # 🦭 is not on the palette, which is the whole point.
    find(".emoji-input").set("🦭")
    click_button "Add activity"

    assert_no_selector "dialog[open]"
    assert_equal "🦭", vacations(:beach).events.find_by(name: "Seal watching").emoji
  end

  test "the palette still fills the field, and tapping again clears it" do
    sign_in_as users(:alice)
    visit new_vacation_event_path(vacations(:beach), kind: "activity")
    assert_selector "dialog[open]"

    find(".emoji-option[data-emoji='🏖️']").click
    assert_equal "🏖️", find(".emoji-input").value

    find(".emoji-option[data-emoji='🏖️']").click
    assert_equal "", find(".emoji-input").value
  end
  test "every emoji is reachable without knowing an OS shortcut" do
    sign_in_as users(:alice)
    visit new_vacation_event_path(vacations(:beach), kind: "activity")
    assert_selector "dialog[open]"
    fill_in "Name", with: "Seal watching"

    # There is no web API to open the OS emoji panel on a desktop, so the app has
    # to offer the whole set itself. 🦭 is deliberately not one of the eighteen.
    click_button "All emoji"
    assert_selector ".emoji-grid .emoji-option", minimum: 100, wait: 5

    fill_in "Search emoji", with: "seal"
    assert_selector ".emoji-grid .emoji-option[data-emoji='🦭']", wait: 5
    find(".emoji-grid .emoji-option[data-emoji='🦭']").click

    # Picking is a decision, so the panel closes and the field holds it.
    assert_no_selector ".emoji-panel", visible: true
    assert_equal "🦭", find(".emoji-input").value

    click_button "Add activity"
    assert_no_selector "dialog[open]"
    assert_equal "🦭", vacations(:beach).events.find_by(name: "Seal watching").emoji
  end

  test "searching by name, and saying so when nothing matches" do
    sign_in_as users(:alice)
    visit new_vacation_event_path(vacations(:beach), kind: "activity")
    assert_selector "dialog[open]"
    click_button "All emoji"
    assert_selector ".emoji-grid .emoji-option", minimum: 100, wait: 5

    # The CLDR names are what people actually search: "pizza", not "U+1F355".
    fill_in "Search emoji", with: "pizza"
    assert_selector ".emoji-grid .emoji-option[data-emoji='🍕']", wait: 5

    fill_in "Search emoji", with: "zzzznope"
    assert_text "No emoji matches that.", wait: 5
  end
end
