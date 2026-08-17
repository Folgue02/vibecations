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
    # The form is an overlay: saving closes it and morph-refreshes the page in
    # place, so wait for the flash before reading the refreshed itinerary.
    assert_text "Event added"

    click_button "Events"
    assert_text "Museum"
    assert_text "€20.00"
  end

  test "the cost editor adds and removes rows" do
    visit new_vacation_event_path(@beach, kind: "activity")
    assert_selector "[data-cost-lines-target='row']", count: 1 # a starter row

    click_button "Add cost"
    assert_selector "[data-cost-lines-target='row']", count: 2

    all("[data-cost-lines-target='row']").last.find("button[aria-label='Remove cost']").click
    assert_selector "[data-cost-lines-target='row']", count: 1
  end

  test "removing a saved cost line actually deletes it" do
    # Regression: fields_for appends its hidden id AFTER the partial's row div,
    # so the id landed outside the row. The remove button then saw no id, treated
    # a saved line as new and dropped the row from the DOM — the orphaned id
    # submitted without an amount, reject_if discarded it, and the line survived.
    event = @beach.events.create!(name: "Boat", kind: :activity, created_by: users(:alice),
                                  starts_at: Time.zone.local(2026, 8, 2, 10))
    line = event.cost_lines.create!(label: "Charter", category: "misc", amount: 8000)

    visit edit_event_path(event)
    find("button[aria-label='Remove cost']", match: :first).click
    click_button "Save activity"

    assert_text "Event updated"
    assert_empty event.cost_lines.reload
    assert_not CostLine.exists?(line.id)
  end
end
