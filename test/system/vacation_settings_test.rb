require "application_system_test_case"

class VacationSettingsTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach) # author alice
    @beach.events.create!(name: "Snorkel", kind: :activity)
    sign_in_as users(:alice)
  end

  test "the author disables reactions from settings and the react control disappears" do
    visit vacation_path(@beach)
    click_button "Events" # the trip page lands on Home
    assert_button "React" # available by default

    find(".trip-block").click # back to Home, where the hero and its gear live
    click_link "Settings"     # the gear in the trip header
    uncheck "Enable reactions"
    click_button "Save settings"
    assert_text "Settings saved."

    click_button "Events"
    assert_no_button "React"
  end
end
