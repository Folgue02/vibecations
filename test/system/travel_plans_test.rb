require "application_system_test_case"

class TravelPlansTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach) # author alice
    sign_in_as users(:alice)
  end

  test "a member sets their arrival inline and it persists" do
    visit vacation_path(@beach)
    click_button "Arrivals & departures"

    # Native date/time inputs are locale-sensitive to typed keys, so set the ISO
    # values directly.
    execute_script(<<~JS)
      document.querySelector("input[name='travel_plan[arrival_on]']").value = '2026-08-02'
      document.querySelector("input[name='travel_plan[arrival_time]']").value = '09:30'
    JS
    click_button "Save travel"

    assert_text "Your travel was saved."
    click_button "Arrivals & departures"
    # The form comes back pre-filled with what was saved.
    assert_field "travel_plan[arrival_on]", with: "2026-08-02"
    assert_button "Clear" # an existing plan can be cleared
  end
end
