require "application_system_test_case"

class TravelPlansTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach) # author alice
    sign_in_as users(:alice)
  end

  # The switch and the mode picker are styled labels over sr-only radios, so the
  # input itself isn't clickable — click the label, as a person does.
  def pick(id)
    find("label[for='#{id}']").click
  end

  # Native date inputs ignore typed ISO values in headless Chrome.
  def set_value(selector, value)
    page.execute_script(<<~JS, selector, value)
      const el = document.querySelector(arguments[0])
      el.value = arguments[1]
      el.dispatchEvent(new Event("input", { bubbles: true }))
    JS
  end

  test "a member sets their arrival via the modal and it persists" do
    visit vacation_path(@beach)
    click_button "Travel"
    click_link "Add yours"
    assert_selector "dialog[open]"

    # Native date/time inputs are locale-sensitive to typed keys, so set the ISO
    # values directly.
    execute_script(<<~JS)
      const on = document.querySelector("input[name='travel_plan[arrival_on]']")
      on.value = '2026-08-02'
      on.dispatchEvent(new Event('input', { bubbles: true }))
      document.querySelector("input[name='travel_plan[arrival_time]']").value = '09:30'
    JS
    within("dialog[open]") { click_button "Save travel" }

    assert_no_selector "dialog[open]"
    assert_text "Your travel was saved."

    # Persisted: reopening the modal shows what was saved, and it can be cleared.
    click_button "Travel"
    click_link "Edit travel"
    assert_field "travel_plan[arrival_on]", with: "2026-08-02"
    assert_button "Clear"
  end

  test "saying you're not travelling puts the journey inputs away" do
    visit new_vacation_travel_plan_path(@beach)
    assert_selector "dialog[open]"

    assert_field "travel_plan[arrival_on]", visible: true
    pick "arrival_state_not_travelling"
    assert_no_field "travel_plan[arrival_on]", visible: true
    assert_field "travel_plan[arrival_note]", visible: true, wait: 2

    # The legs are independent — putting one away must not touch the other.
    assert_field "travel_plan[departure_on]", visible: true

    pick "arrival_state_scheduled"
    assert_field "travel_plan[arrival_on]", visible: true
  end

  test "the number field is named by how you travel, and a car is never asked" do
    visit new_vacation_travel_plan_path(@beach)
    assert_selector "dialog[open]"

    # Nothing chosen yet: the app has no idea what to call the number, so it
    # doesn't ask.
    assert_no_field "travel_plan[arrival_reference]", visible: true

    pick "arrival_mode_plane"
    assert_field "travel_plan[arrival_reference]", visible: true
    assert_text "Flight number (optional)"

    pick "arrival_mode_train"
    assert_text "Train number (optional)"
    assert_no_text "Flight number (optional)"

    pick "arrival_mode_car"
    assert_no_field "travel_plan[arrival_reference]", visible: true
  end

  test "the boarding pass collapses to a row when neither leg is a journey" do
    @beach.travel_plans.create!(user: users(:alice), arrival_state: "not_travelling",
                                departure_state: "not_travelling")
    visit vacation_path(@beach, tab: "travel")

    assert_text "Here the whole time"
    assert_no_selector ".tp-perf", visible: true

    # One real leg is enough to bring the ticket back.
    @beach.travel_plans.find_by(user: users(:alice)).update!(departure_on: @beach.end_date)
    visit vacation_path(@beach, tab: "travel")
    assert_selector ".tp-perf", visible: true
  end
  test "picking a date then saying you're already there saves what you last chose" do
    visit new_vacation_travel_plan_path(@beach)
    assert_selector "dialog[open]"

    execute_script(<<~JS)
      const on = document.querySelector("input[name='travel_plan[arrival_on]']")
      on.value = '2026-08-03'
      on.dispatchEvent(new Event('input', { bubbles: true }))
    JS
    pick "arrival_state_not_travelling"
    fill_in "travel_plan[arrival_note]", with: "I live here"
    within("dialog[open]") { click_button "Save travel" }
    assert_text "Your travel was saved."

    plan = @beach.travel_plans.find_by(user: users(:alice))
    assert plan.arrival_not_travelling?, "the switch was the last thing they touched"
    assert_nil plan.arrival_on
    assert_equal "I live here", plan.arrival_note, "and their note survived"
    assert_text "Already there"
  end

  test "a member with no plan yet gets one call to action, not two" do
    visit vacation_path(@beach, tab: "travel")

    assert_link "Add yours"
    assert_no_link "Edit travel", visible: :all
  end
  # ---- Two location fields on one screen ----------------------------------

  def leg_field(leg)
    all(".location-field")[leg == :arrival ? 0 : 1]
  end

  test "opening one picker closes the other" do
    visit new_vacation_travel_plan_path(@beach)
    assert_selector "dialog[open]"

    # Two open panels would be two crosshairs and two "Use this spot" buttons,
    # with nothing saying which belongs to which leg.
    leg_field(:arrival).find(".location-pick").click
    assert_selector ".location-map.leaflet-container", count: 1, wait: 5

    leg_field(:departure).find(".location-pick").click
    assert_equal 1, all(".location-picker:not([hidden])").size
    assert_equal "false", leg_field(:arrival).find(".location-pick")["aria-expanded"]
    assert_equal "true", leg_field(:departure).find(".location-pick")["aria-expanded"]
  end

  test "the departure map opens where the arrival was pinned" do
    visit new_vacation_travel_plan_path(@beach)
    assert_selector "dialog[open]"

    arrival = leg_field(:arrival)
    arrival.find(".location-pick").click
    assert_selector ".location-map.leaflet-container", wait: 5
    click_button "Use this spot"
    arrival_lat = arrival.find("input[name='travel_plan[arrival_latitude]']", visible: false).value
    assert_not_equal "", arrival_lat

    # Leaving from where you landed is the common case, so the second map opens
    # there rather than on the world. Read the coordinates the panel itself
    # reports — that is the crosshair's own position.
    leg_field(:departure).find(".location-pick").click
    assert_selector ".location-picker:not([hidden]) .location-map.leaflet-container", wait: 5
    shown = find(".location-picker:not([hidden]) [data-location-autocomplete-target='coords']").text
    assert_in_delta arrival_lat.to_f, shown.split(",").first.to_f, 0.01,
                    "the departure map should open on the arrival pin, not the world"

    # And the arrival pin stays visible while you decide, as reference.
    assert_selector ".location-picker:not([hidden]) .leaflet-overlay-pane path", wait: 5
  end

  # The panel says who to expect and when, so a journey outranks someone who
  # lives there. SQL sorts NULL arrival dates first, which put exactly the wrong
  # people at the top.
  test "people with a journey come first, soonest first; already-there goes last" do
    here = User.create!(email: "local@example.com", password: "password123", nickname: "Local Luis")
    late = User.create!(email: "late@example.com", password: "password123", nickname: "Late Lena")
    soon = User.create!(email: "soon@example.com", password: "password123", nickname: "Soon Sara")
    [ here, late, soon ].each { |u| @beach.memberships.create!(user: u, role: :tourist, status: :accepted) }

    @beach.travel_plans.create!(user: here, arrival_state: "not_travelling",
                                departure_state: "not_travelling")
    @beach.travel_plans.create!(user: late, arrival_on: @beach.start_date + 3)
    @beach.travel_plans.create!(user: soon, arrival_on: @beach.start_date)

    visit vacation_path(@beach, tab: "travel")
    # The tab name matches both the panel and its nav button.
    names = page.find("div[data-tabs-target=panel][data-tab-name=travel]").text
    assert_operator names.index("Soon Sara"), :<, names.index("Late Lena")
    assert_operator names.index("Late Lena"), :<, names.index("Local Luis"),
                    "someone already there has nothing to expect and goes last"
  end

  # The picker says it before the server has to: a departure cannot offer a day
  # before the arrival. Only a floor — capping the arrival by a departure already
  # typed makes the first field you fill refuse dates, which reads as broken.
  test "the departure picker cannot go back before the arrival" do
    visit vacation_path(@beach, tab: "travel")
    click_link "Add yours"
    assert_selector "dialog[open]"

    set_value "input[name='travel_plan[arrival_on]']", "2026-08-03"
    assert_equal "2026-08-03", find("input[name='travel_plan[departure_on]']", visible: :all)[:min]
    assert_empty find("input[name='travel_plan[arrival_on]']")[:max].to_s
  end
end
