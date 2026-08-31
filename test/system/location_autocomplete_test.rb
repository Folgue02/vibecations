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

  # This used to assert the opposite: typing cleared the coordinates, because one
  # text field carried both the name and the place and they could contradict each
  # other. They are separate things now, so typing is *relabelling* — see
  # docs/history/LOCATION_PICKER_PLAN.md. Renaming a pin is the whole point of the
  # feature; losing the pin while doing it was the bug.
  test "editing the text keeps the pin — renaming a place does not move it" do
    beach = vacations(:beach)
    sign_in_as users(:bob)
    visit new_vacation_event_path(beach, kind: "activity")

    fill_in "Location (optional)", with: "Rome"
    find("li.mention-option", text: "Rome (stubbed)").click
    assert_equal "41.9028", find("input[name='event[latitude]']", visible: false).value

    fill_in "Location (optional)", with: "The steps behind the Pantheon"
    assert_equal "41.9028", find("input[name='event[latitude]']", visible: false).value
    assert_text "Pinned here · you named it"
  end

  test "accepting a different suggestion replaces both — the one deliberate re-decision" do
    beach = vacations(:beach)
    sign_in_as users(:bob)
    visit new_vacation_event_path(beach, kind: "activity")

    fill_in "Location (optional)", with: "Rome"
    find("li.mention-option", text: "Rome (stubbed)").click
    assert_text "Pinned from search"

    fill_in "Location (optional)", with: "Milan"
    find("li.mention-option", text: "Milan (stubbed)").click
    assert_field "Location (optional)", with: "Milan (stubbed)"
    assert_text "Pinned from search"
  end

  test "a location with no pin says so, once, without calling it a mistake" do
    beach = vacations(:beach)
    sign_in_as users(:bob)
    visit new_vacation_event_path(beach, kind: "activity")

    fill_in "Location (optional)", with: "That fish place Ana mentioned"

    # Plenty of locations are free text and none of them are errors: the
    # consequence is stated in the row and never repeated as a warning.
    assert_text "Text only — nothing to put on the trip map."
    assert_equal "", find("input[name='event[latitude]']", visible: false).value
  end

  test "the pin and the text clear separately" do
    beach = vacations(:beach)
    sign_in_as users(:bob)
    visit new_vacation_event_path(beach, kind: "activity")

    fill_in "Location (optional)", with: "Rome"
    find("li.mention-option", text: "Rome (stubbed)").click
    assert_text "Pinned from search"

    # Removing the pin leaves the name behind, and says in place that it left
    # the map. Two objects, two clears.
    find("[data-location-autocomplete-target='pinnedRow'] button[aria-label='Remove the pin']").click
    assert_text "Text only"
    assert_field "Location (optional)", with: "Rome (stubbed)"
    assert_equal "", find("input[name='event[latitude]']", visible: false).value
  end
  # ---- Pointing at it -----------------------------------------------------

  test "you can point at a place you cannot name" do
    beach = vacations(:beach)
    sign_in_as users(:bob)
    visit new_vacation_event_path(beach, kind: "activity")

    fill_in "Name", with: "The trailhead"
    find(".location-pick").click
    assert_selector ".location-map.leaflet-container", wait: 5

    # The crosshair is fixed at the centre; you move the world under it. Tapping
    # only moves the map — the commit is always the button.
    find(".location-map").click
    click_button "Use this spot"

    assert_no_selector ".location-picker", visible: true
    assert_text "Pinned here"
    assert_not_equal "", find("input[name='event[latitude]']", visible: false).value

    # The name stayed empty on purpose: a pin never writes in the field.
    assert_field "Location (optional)", with: ""

    click_button "Add activity"
    assert_text "The trailhead"
    event = beach.events.order(:created_at).last
    assert_predicate event, :located?, "the point survived the save"
    assert_equal "", event.location.to_s
  end

  test "a pinned place can be given your own words" do
    beach = vacations(:beach)
    sign_in_as users(:bob)
    visit new_vacation_event_path(beach, kind: "activity")

    find(".location-pick").click
    assert_selector ".location-map.leaflet-container", wait: 5
    click_button "Use this spot"
    assert_text "Pinned here"

    # Your words for the place, the map's fact about where it is — the pair that
    # was impossible to hold at once before.
    fill_in "Location (optional)", with: "Where the path starts"
    assert_text "Pinned here · you named it"
    assert_not_equal "", find("input[name='event[latitude]']", visible: false).value
  end

  test "cancelling the picker decides nothing" do
    beach = vacations(:beach)
    sign_in_as users(:bob)
    visit new_vacation_event_path(beach, kind: "activity")

    find(".location-pick").click
    assert_selector ".location-map.leaflet-container", wait: 5
    find(".location-map").click
    click_button "Cancel"

    assert_no_selector ".location-picker", visible: true
    assert_equal "", find("input[name='event[latitude]']", visible: false).value
  end
  # ---- The nearest street --------------------------------------------------

  test "a dropped pin offers a name, and never writes one" do
    beach = vacations(:beach)
    sign_in_as users(:bob)
    visit new_vacation_event_path(beach, kind: "activity")

    find(".location-pick").click
    assert_selector ".location-map.leaflet-container", wait: 5
    assert_text "Nearest ·", wait: 5   # what is at the crosshair, while deciding
    click_button "Use this spot"

    # Offered as a chip. The field stays exactly as the reader left it: empty.
    assert_field "Location (optional)", with: ""
    assert_selector ".location-suggest", wait: 5
    assert_text "Name it"

    find(".location-suggest").click
    assert_no_selector ".location-suggest", visible: true
    assert_not_equal "", find("#event_location").value
    assert_text "Pinned here · you named it"
  end

  test "declining the suggestion costs nothing — the pin captions itself" do
    beach = vacations(:beach)
    sign_in_as users(:bob)
    visit new_vacation_event_path(beach, kind: "activity")

    fill_in "Name", with: "The trailhead"
    find(".location-pick").click
    assert_selector ".location-map.leaflet-container", wait: 5
    assert_text "Nearest ·", wait: 5
    click_button "Use this spot"
    assert_selector ".location-suggest", wait: 5

    # The row already says where it is, so an unnamed pin reads fine forever.
    assert_text "Pinned here · Near"
    click_button "Add activity"
    assert_no_selector "dialog[open]"

    saved = beach.events.find_by(name: "The trailhead")
    assert_predicate saved, :located?, "a nameless location still keeps its point"
    assert_equal "", saved.location.to_s
  end

  # Every map showing these tiles owes the credit, not just the big one — this
  # picker used to be built with attributionControl: false and carried none.
  test "the picker's map credits its sources, folded behind the (i)" do
    sign_in_as users(:bob)
    visit new_vacation_event_path(vacations(:beach), kind: "activity")
    assert_selector "dialog[open]"
    find(".location-field [data-location-autocomplete-target='pick']").click
    assert_selector ".location-field .leaflet-container", wait: 5

    within(".location-field") do
      assert_selector ".map-credit-toggle"
      find(".map-credit-toggle").click
      assert_link "OpenStreetMap"
      assert_link "MapTiler"
    end
  end
end
