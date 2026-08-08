require "application_system_test_case"

# The end picker can't be set before the start (server already enforces it; this
# keeps the pickers in step). Native date/datetime inputs are awkward to type
# into via Selenium, so we set the value and fire its event directly.
class DateRangeBoundsTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach) # Aug 1–8
    sign_in_as users(:bob)
  end

  def set_value(selector, value)
    page.execute_script(<<~JS, selector, value)
      const el = document.querySelector(arguments[0])
      el.value = arguments[1]
      el.dispatchEvent(new Event("input", { bubbles: true }))
    JS
  end

  test "a stay's check-out can't be set before check-in" do
    visit new_vacation_stay_path(@beach)
    set_value "input[name='stay[start_date]']", "2026-08-04"
    assert_selector "input[name='stay[end_date]'][min='2026-08-04']"
  end

  test "a place's end date can't be set before its start" do
    visit new_vacation_event_path(@beach, kind: "place")
    set_value "input[name='event[start_on]']", "2026-08-03"
    assert_selector "input[name='event[end_on]'][min='2026-08-03']"
  end

  test "an activity's end can't be set before its start" do
    visit new_vacation_event_path(@beach, kind: "activity")
    set_value "input[name='event[start_at_local]']", "2026-08-05T14:00"
    assert_selector "input[name='event[end_at_local]'][min='2026-08-05T14:00']", visible: :all
  end
end
