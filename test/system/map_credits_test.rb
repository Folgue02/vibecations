require "application_system_test_case"

# The map credit is required — OpenStreetMap's data is ODbL and MapTiler's terms
# ask for theirs — but a permanent bar across the bottom of the map is not. It
# folds behind an (i), and must still be one tap away.
class MapCreditsTest < ApplicationSystemTestCase
  setup do
    @trip = vacations(:beach)
    @trip.events.create!(name: "Harbour", kind: :place, status: :confirmed, all_day: true,
      created_by: @trip.author, starts_at: @trip.start_date, ends_at: @trip.start_date + 1,
      location: "H", latitude: 41.38, longitude: 2.17)
    sign_in_as users(:alice)
    page.driver.browser.manage.window.resize_to(1200, 900)
    visit vacation_path(@trip, tab: "map")
    assert_selector ".map-canvas .leaflet-container", wait: 5
    sleep 1.0
  end

  # Scoped to the Map tab's own canvas: the trip page carries a second Leaflet
  # map inside each located event's card, and an unscoped query finds that one.
  def credit_display
    page.evaluate_script(<<~JS)
      getComputedStyle(document.querySelector(".map-canvas .map-credit")).display
    JS
  end

  test "the credit is folded away, and one tap brings it back" do
    assert_equal "none", credit_display

    within(".map-canvas") { find(".map-credit-toggle").click }
    assert_equal "block", credit_display

    within(".map-canvas") do
      assert_link "OpenStreetMap"
      assert_link "MapTiler"
    end
  end

  test "Leaflet's own prefix is gone, the licences' credit is not" do
    text = page.evaluate_script(<<~JS)
      document.querySelector(".map-canvas .map-credit").textContent
    JS
    assert_not text.include?("Leaflet"), "Leaflet asks for credit as a courtesy, not a condition"
    assert_includes text, "MapTiler"
    assert_includes text, "OpenStreetMap"
  end
end
