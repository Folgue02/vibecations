require "application_system_test_case"

class TravelPlansTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach) # author alice
    sign_in_as users(:alice)
  end

  test "a member sets their arrival via the modal and it persists" do
    visit vacation_path(@beach)
    click_button "Travel"
    click_link "Add your arrival & departure"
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
    click_link "Edit your arrival & departure"
    assert_field "travel_plan[arrival_on]", with: "2026-08-02"
    assert_button "Clear"
  end
end
