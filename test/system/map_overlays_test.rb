require "application_system_test_case"

# Tapping a pin used to *navigate*: these addresses are overlays, and following
# one normally lands on the trip page with that tab open — so a pin on the Map
# threw you out to Events. They open into the modal frame now, as a sheet over
# the map you were reading.
class MapOverlaysTest < ApplicationSystemTestCase
  setup do
    @trip = vacations(:beach)
    @trip.events.create!(name: "Harbour", kind: :place, status: :confirmed, all_day: true,
      created_by: @trip.author, starts_at: @trip.start_date, ends_at: @trip.start_date + 1,
      location: "Harbour", latitude: 41.38, longitude: 2.17)
    @plan = @trip.travel_plans.create!(user: users(:bob), arrival_on: @trip.start_date,
      arrival_mode: "plane", arrival_reference: "BA2490", arrival_place: "Airport",
      arrival_latitude: 41.30, arrival_longitude: 2.08)
    sign_in_as users(:alice)
    page.driver.browser.manage.window.resize_to(1300, 950)
  end

  test "a pin opens its sheet over the map, without changing tab" do
    visit vacation_path(@trip, tab: "map")
    assert_selector ".map-canvas .leaflet-container", wait: 5
    sleep 1.2

    first(".leaflet-marker-icon").click
    find(".leaflet-popup a[data-turbo-frame=modal]", match: :first).click

    assert_selector "dialog[open]", wait: 5
    assert_equal "map", page.evaluate_script(
      "document.querySelector('[data-tabs-target=panel]:not([hidden])').dataset.tabName"
    )
  end

  test "a travel pin opens the boarding pass, not the Travel tab" do
    visit travel_plan_path(@plan)
    assert_selector "dialog[open]"
    within("dialog[open]") do
      assert_text users(:bob).display_name
      assert_text "BA2490" # the pass itself, not a page listing everyone's
    end
  end

  test "a pass can still be read once the trip is over" do
    @trip.update!(status: :finished)
    visit travel_plan_path(@plan)
    assert_selector "dialog[open]"
    assert_text "BA2490"
  end

  test "someone not on the trip cannot read a pass" do
    sign_in_as users(:carol)
    visit travel_plan_path(@plan)
    assert_no_selector "dialog[open]"
  end
end
