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
end
