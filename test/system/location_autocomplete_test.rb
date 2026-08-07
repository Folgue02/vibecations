require "application_system_test_case"

class LocationAutocompleteTest < ApplicationSystemTestCase
  # Test env uses the network-free Geocoding::Stub, which echoes the query as
  # "<q> (stubbed)" at a fixed point.
  test "picking a suggestion fills the location and its coordinates" do
    beach = vacations(:beach)
    sign_in_as users(:bob)
    visit new_vacation_event_path(beach, kind: "activity")

    fill_in "Name", with: "Sightseeing"
    fill_in "Location (optional)", with: "Rome"
    find("li.mention-option", text: "Rome (stubbed)").click

    assert_field "Location (optional)", with: "Rome (stubbed)"
    assert_equal "41.9028", find("input[name='event[latitude]']", visible: false).value

    click_button "Add activity"
    assert_text "Sightseeing" # wait for the redirect to the trip before hitting the DB
    event = beach.events.order(:created_at).last
    assert_equal "Rome (stubbed)", event.location
    assert_in_delta 41.9028, event.latitude.to_f, 0.001
    assert_in_delta 12.4964, event.longitude.to_f, 0.001
  end

  test "editing the text after picking clears the stale coordinates" do
    beach = vacations(:beach)
    sign_in_as users(:bob)
    visit new_vacation_event_path(beach, kind: "activity")

    fill_in "Location (optional)", with: "Rome"
    find("li.mention-option", text: "Rome (stubbed)").click
    assert_equal "41.9028", find("input[name='event[latitude]']", visible: false).value

    fill_in "Location (optional)", with: "Rome nearby" # free typing invalidates the pick
    assert_equal "", find("input[name='event[latitude]']", visible: false).value
  end
end
