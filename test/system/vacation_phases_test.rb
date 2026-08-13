require "application_system_test_case"

class VacationPhasesTest < ApplicationSystemTestCase
  test "clicking the status pill opens the phases explainer, marking the current one" do
    beach = vacations(:beach) # defaults to planning
    sign_in_as users(:bob)

    visit vacation_path(beach)
    assert_no_selector "dialog[open]"

    find("button[title='What do the phases mean?']").click
    assert_selector "dialog[open]", text: "Trip phases"
    within "dialog[open]" do
      assert_text "Idea"
      assert_text "Planning"
      assert_text "On course"
      assert_text "Finished"
      assert_text "You're here" # the current phase is marked
    end
  end
end
