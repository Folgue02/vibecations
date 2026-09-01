require "application_system_test_case"

class MapTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach)
    @beach.events.create!(name: "Colosseum", kind: :activity, latitude: 41.8902, longitude: 12.4922,
                          starts_at: Time.zone.local(2026, 8, 2, 10))
    @beach.events.create!(name: "Rome", kind: :place, all_day: true, latitude: 41.9028, longitude: 12.4964,
                          starts_at: Date.new(2026, 8, 2), ends_at: Date.new(2026, 8, 4))
    @beach.stays.create!(name: "Hotel Roma", start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 3),
                         latitude: 41.9009, longitude: 12.5000)
    sign_in_as users(:bob)
  end

  test "the Events Map view pins located events and stays" do
    visit vacation_path(@beach)
    click_button "Events" # the trip page lands on Home
    click_button "Map" # List / Map segmented toggle inside the Events panel
    assert_selector "[data-controller='map'] .leaflet-container" # Leaflet initialised
    assert_selector ".map-pin", minimum: 3                      # activity + place + stay
  end

  # There is no standalone event page: the detail URL opens the sheet over the
  # trip page, and the sheet folds its map behind the location line so it doesn't
  # open tall on a phone.
  test "a located event shows a map behind the location line of its detail sheet" do
    event = @beach.events.find_by(name: "Colosseum")
    visit event_path(event)
    assert_selector "dialog[open]"
    assert_no_selector "dialog[open] [data-controller='map']", visible: true # collapsed by default

    find("dialog[open] [aria-label='Show or hide the map']").click
    assert_selector "dialog[open] [data-controller='map'] .leaflet-container"
    assert_selector "dialog[open] .map-pin"
  end
end
