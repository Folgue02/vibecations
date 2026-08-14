require "application_system_test_case"

class VacationDeleteTest < ApplicationSystemTestCase
  test "the author deletes a trip from the edit modal, after confirming" do
    beach = vacations(:beach)
    sign_in_as users(:alice) # author

    visit vacation_path(beach)
    within(".trip-hero") { click_link "Edit" }
    assert_selector "dialog[open]"

    accept_confirm(/Delete .*Beach trip/) do
      within("dialog[open]") { click_button "Delete vacation" }
    end

    # Breaks out of the modal frame: full navigation to the vacations list.
    assert_text "Vacation deleted."
    assert_no_selector "dialog[open]"
    assert_nil Vacation.find_by(id: beach.id)
  end

  test "dismissing the confirm keeps the trip" do
    beach = vacations(:beach)
    sign_in_as users(:alice)

    visit vacation_path(beach)
    within(".trip-hero") { click_link "Edit" }
    dismiss_confirm do
      within("dialog[open]") { click_button "Delete vacation" }
    end

    assert Vacation.exists?(beach.id)
  end
end
