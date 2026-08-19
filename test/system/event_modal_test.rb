require "application_system_test_case"

# The new/edit event forms open as a Turbo modal (desktop) / bottom-sheet (mobile)
# over the trip page; saving closes the modal and refreshes the itinerary in place.
class EventModalTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach)
    sign_in_as users(:alice) # author → manager
  end

  test "adding an activity via the modal closes it and refreshes the itinerary" do
    visit vacation_path(@beach)
    click_button "Events" # the trip page lands on Home
    first(:link, "Add activity").click

    within "dialog[open]" do
      fill_in "Name", with: "Kayaking"
      find("button[type=submit]").click
    end

    assert_no_selector "dialog[open]"        # modal closed
    assert_text "Kayaking"                   # itinerary refreshed with the new event
  end

  test "editing an event via the modal refreshes the card" do
    event = @beach.events.create!(name: "Colosseum", kind: :activity,
                                  starts_at: Time.zone.local(2026, 8, 2, 10))
    visit vacation_path(@beach)
    click_button "Events" # the trip page lands on Home
    within("##{dom_id(event)}") { click_link "Edit" }

    within "dialog[open]" do
      fill_in "Name", with: "Colosseum tour"
      find("button[type=submit]").click
    end

    assert_no_selector "dialog[open]"
    assert_text "Colosseum tour"
  end
end
