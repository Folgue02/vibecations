require "application_system_test_case"

# One popup shell, four kinds. Every kind fills the same slots, and the kind
# *word* is always beside the colour — a coloured bar means nothing to someone
# who can't tell green from amber.
class MapPinPopupTest < ApplicationSystemTestCase
  setup do
    @trip = vacations(:beach)
    @place = @trip.events.create!(name: "Barcelona", kind: :place, status: :confirmed, all_day: true,
      created_by: @trip.author, starts_at: @trip.start_date, ends_at: @trip.start_date + 3,
      location: "Barcelona", latitude: 41.3874, longitude: 2.1686)
    sign_in_as users(:alice)
    page.driver.browser.manage.window.resize_to(1300, 950)
  end

  def open_map
    visit vacation_path(@trip, tab: "map")
    assert_selector ".map-canvas .leaflet-container", wait: 5
    sleep 1.2
  end

  # A fresh map each time: an open popup covers the very pins we still have to
  # try, and Chrome refuses to click through it.
  def open_pin(name)
    open_map
    count = all(".map-canvas .leaflet-marker-icon").size
    count.times do |i|
      all(".map-canvas .leaflet-marker-icon")[i]&.click
      sleep 0.4
      return if page.has_selector?(".pin", text: name, wait: 1)

      open_map
    end
    flunk "no pin opened for #{name}"
  end

  test "a place says its kind, its span, and what is inside it" do
    @trip.events.create!(name: "Museum", kind: :activity, status: :confirmed, parent: @place,
      created_by: @trip.author, starts_at: Time.zone.parse("#{@trip.start_date + 1} 10:00"),
      latitude: 41.3851, longitude: 2.1810)
    open_pin("Barcelona")

    within(".pin", text: "Barcelona") do
      assert_text "PLACE"
      assert_text "Aug 1 – Aug 4 · 4 days"
      assert_text "1 activity"
      assert_link "Details"
    end
  end

  test "an activity names the place it sits in, its cost and its reactions" do
    act = @trip.events.create!(name: "Picasso Museum", kind: :activity, status: :confirmed,
      parent: @place, created_by: @trip.author,
      starts_at: Time.zone.parse("#{@trip.start_date + 1} 10:00"),
      ends_at: Time.zone.parse("#{@trip.start_date + 1} 13:00"),
      latitude: 41.3851, longitude: 2.1810)
    act.cost_lines.create!(category: :tickets, amount: 18)
    act.reactions.create!(user: users(:bob), reaction: "fun")

    open_pin("Picasso Museum")
    within(".pin", text: "Picasso Museum") do
      assert_text "ACTIVITY · IN BARCELONA"
      assert_text "3h"
      assert_text "18"
      assert_text "1" # the reaction count
    end
  end

  test "a stay counts nights and a travel leg names whose it is" do
    @trip.stays.create!(name: "Hostel Gòtic", start_date: @trip.start_date,
      end_date: @trip.start_date + 3, created_by: @trip.author, price: 420,
      address: "Gòtic", latitude: 41.4036, longitude: 2.1580)
    @trip.travel_plans.create!(user: users(:bob), arrival_on: @trip.start_date,
      arrival_time: Time.zone.parse("14:35"), arrival_mode: "plane", arrival_reference: "BA2490",
      arrival_place: "El Prat", arrival_latitude: 41.2974, arrival_longitude: 2.0833)

    open_pin("Hostel Gòtic")
    within(".pin", text: "Hostel Gòtic") do
      assert_text "STAY"
      assert_text "3 nights"
      assert_text "total"
    end

    open_pin("El Prat")
    within(".pin", text: "El Prat") do
      assert_text "TRAVEL · ARRIVAL"
      assert_text "14:35"
      assert_text users(:bob).display_name # whose leg it is comes first
      assert_text "BA2490"
    end
  end

  # A time nobody set says so: a blank line reads as a rendering fault.
  test "an activity with no time still has a when line" do
    @trip.events.create!(name: "Dinner somewhere", kind: :activity, status: :confirmed,
      created_by: @trip.author, all_day: true, starts_at: @trip.start_date + 1,
      latitude: 41.3990, longitude: 2.1600)
    open_pin("Dinner somewhere")
    assert_selector ".pin-when", text: /Aug 2/
    # The same clock the itinerary rows carry, so "when" looks like "when".
    assert_selector ".pin-when svg"
  end

  # A sheet, not a dropdown: three destinations with names and icons need more
  # room than a 300px bubble.
  test "Directions opens a sheet naming the three apps and where to" do
    open_pin("Barcelona")
    within(".pin", text: "Barcelona") do
      assert_no_link "Google Maps" # not in the bubble
      click_link "Directions"
    end

    assert_selector "dialog[open]"
    within("dialog[open]") do
      assert_text "Directions to Barcelona"
      assert_link "Open in Google Maps"
      assert_link "Open in Apple Maps"
      assert_link "Open in Waze"
    end
  end

  test "several things at one address are listed, not picked between" do
    # Same coordinates as the place.
    @trip.stays.create!(name: "Upstairs flat", start_date: @trip.start_date,
      end_date: @trip.start_date + 2, created_by: @trip.author, price: 200,
      address: "Barcelona", latitude: 41.3874, longitude: 2.1686)
    open_map

    first(".map-canvas .leaflet-marker-icon").click
    sleep 0.5
    assert_selector ".pin.is-stack"
    within(".pin.is-stack") do
      assert_text "2 THINGS HERE" # capitalised by CSS
      assert_selector ".pin-row", count: 2
      assert_text "Upstairs flat"
      assert_text "Barcelona"
    end
  end
end
