require "application_system_test_case"

class VacationTabsTest < ApplicationSystemTestCase
  setup do
    @alice = users(:alice)
    @beach = vacations(:beach)
    sign_in_as @alice
  end

  test "clicking a tab switches the visible panel" do
    visit vacation_path(@beach)
    assert_selector "[data-tabs-target='panel'][data-tab-name='events']", visible: true

    click_button "Stays"
    assert_selector "[data-tabs-target='panel'][data-tab-name='stays']", visible: true
    assert_no_selector "[data-tabs-target='panel'][data-tab-name='events']", visible: true
  end

  test "the Now tab appears only while on course" do
    visit vacation_path(@beach)
    assert_no_button "Now"

    @beach.update!(status: :on_course)
    visit vacation_path(@beach)
    assert_button "Now"
  end

  test "the Summary tab appears only once finished" do
    visit vacation_path(@beach)
    assert_no_button "Summary"

    @beach.update!(status: :finished)
    visit vacation_path(@beach)
    assert_button "Summary"
  end

  test "the author can start the trip early before its start date" do
    @beach.update!(start_date: Date.current + 5, end_date: nil, status: :planning)
    visit vacation_path(@beach)

    assert_text "This trip hasn't started yet"
    click_button "Start early"

    assert_text "is now on course"
    assert @beach.reload.on_course?
  end
end
