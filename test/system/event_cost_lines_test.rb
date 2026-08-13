require "application_system_test_case"

class EventCostLinesTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach) # Aug 1–8, author alice, guide bob
    sign_in_as users(:bob)
  end

  test "adds an itemised cost to an event and shows the total" do
    visit new_vacation_event_path(@beach, kind: "activity")
    fill_in "Name", with: "Museum"
    select "Tickets", from: "event[cost_lines_attributes][0][category]"
    fill_in "event[cost_lines_attributes][0][amount]", with: "20"
    click_button "Add activity"

    click_button "Events"
    assert_text "Museum"
    assert_text "$20.00"
  end

  test "the cost editor adds and removes rows" do
    visit new_vacation_event_path(@beach, kind: "activity")
    assert_selector "[data-cost-lines-target='row']", count: 1 # a starter row

    click_button "Add cost"
    assert_selector "[data-cost-lines-target='row']", count: 2

    all("[data-cost-lines-target='row']").last.find("button[aria-label='Remove cost']").click
    assert_selector "[data-cost-lines-target='row']", count: 1
  end
end
