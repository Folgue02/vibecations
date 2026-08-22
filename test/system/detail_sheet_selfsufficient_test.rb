require "application_system_test_case"

# The detail sheet is self-sufficient: photos, map + directions and reactions all
# work inside it, and none of them opens a second <dialog> on top of the sheet.
class DetailSheetSelfsufficientTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach)
    @stay = @beach.stays.create!(name: "Seaside Villa",
                                 start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 3),
                                 address: "Via Roma 1", latitude: 41.9, longitude: 12.5)
    @stay.cover_photo.attach(io: File.open(Rails.root.join("test/fixtures/files/sample.png")),
                             filename: "cover.png", content_type: "image/png")
    2.times do |i|
      @stay.photos.attach(io: File.open(Rails.root.join("test/fixtures/files/sample.png")),
                          filename: "photo#{i}.png", content_type: "image/png")
    end
    @event = @beach.events.create!(name: "Colosseum", kind: :activity,
                                   starts_at: Time.zone.local(2026, 8, 2, 10),
                                   location: "Piazza del Colosseo", latitude: 41.89, longitude: 12.49)
  end

  def open_stay_sheet
    visit vacation_path(@beach)
    click_button "Stays"
    # Sync on the panel before clicking a row in it: the click can otherwise land
    # while the tab is still switching, and the failure surfaces as a sheet that
    # never opened.
    assert_selector "[data-tab-name='stays'][data-tabs-target='panel']", visible: true
    within("##{dom_id(@stay)}") { click_link "Seaside Villa" }
    assert_selector "dialog[open]"
  end

  # The sheet opens with the map collapsed behind the location line.
  def expand_map
    find("dialog[open] [aria-label='Show or hide the map']").click
    assert_selector "dialog[open] [data-controller='map']"
  end

  test "a stay sheet with photos and a location nests no dialog at all" do
    sign_in_as users(:alice)
    open_stay_sheet

    assert_equal 1, all("dialog[open]").size
    assert_no_selector "dialog[open] dialog"      # nothing nested, open or closed
    assert_no_selector "dialog[open] [data-controller='map']" # map is collapsed by default
    expand_map
    assert_selector "dialog[open] [data-controller='map']"
    assert_selector "dialog[open] [data-sheet-gallery-target='thumb']", count: 3
  end

  test "the sheet closes its body with a footnote naming who added the item" do
    @stay.update!(created_by: users(:alice))
    sign_in_as users(:alice)
    open_stay_sheet

    within("dialog[open] .form-sheet-body") { assert_text "Added by #{users(:alice).display_name}" }
    # Provenance is a body footnote; the header carries identity only.
    within("dialog[open] .form-sheet-head") { assert_no_text "Added by" }
  end

  test "the sheet header carries the kind line and the footer the actions" do
    sign_in_as users(:alice)
    open_stay_sheet

    within("dialog[open] .form-sheet-head") do
      assert_text "Seaside Villa"
      assert_text "STAY ·" # small-caps kind line
    end
    within("dialog[open] .form-sheet-foot") do
      assert_link "Edit"
      assert_button "Remove"
    end
  end

  test "the location line collapses the map away again" do
    sign_in_as users(:alice)
    open_stay_sheet

    expand_map
    assert_selector "dialog[open] [data-controller='map']"
    within("dialog[open]") { assert_link "Google Maps" }

    find("dialog[open] [aria-label='Show or hide the map']").click
    assert_no_selector "dialog[open] [data-controller='map']"
  end

  test "a located event sheet nests no dialog and shows the map with its directions buttons" do
    sign_in_as users(:alice)
    visit vacation_path(@beach)
    click_button "Events" # the trip page lands on Home
    within("##{dom_id(@event)}") { click_link "Colosseum" }

    assert_selector "dialog[open]"
    assert_no_selector "dialog[open] dialog"
    assert_no_selector "dialog[open] [data-controller='map']" # collapsed by default
    expand_map
    assert_selector "dialog[open] [data-controller='map']"
    within("dialog[open]") do
      assert_link "Google Maps"
      assert_link "Apple Maps"
      assert_link "Waze"
    end
  end

  test "tapping a thumbnail opens the in-sheet photo pane and the arrows page through it" do
    sign_in_as users(:alice)
    open_stay_sheet

    expand_map # so the map doubles as a "the detail pane is showing" marker
    within("dialog[open]") { first("[data-sheet-gallery-target='thumb']").click }

    assert_selector "dialog[open] [data-sheet-gallery-target='image'][data-index='0']"
    assert_no_selector "dialog[open] dialog" # still no nested dialog
    assert_selector "dialog[open] [data-sheet-gallery-target='position']", text: "1/3"
    assert_no_selector "dialog[open] [data-controller='map']" # detail pane is hidden
    # Edit/Remove belong to the stay, not to the photo, so the footer goes away.
    assert_no_selector "dialog[open] .form-sheet-foot", visible: true

    within("dialog[open]") { find("button[title='Next photo']").click }
    assert_selector "dialog[open] [data-sheet-gallery-target='image'][data-index='1']"
    assert_selector "dialog[open] [data-sheet-gallery-target='position']", text: "2/3"
    within("dialog[open]") { find("button[title='Previous photo']").click }
    assert_selector "dialog[open] [data-sheet-gallery-target='image'][data-index='0']"

    # Back via the pane's own button returns to the detail…
    within("dialog[open]") { click_button "Back to details" }
    assert_selector "dialog[open] [data-controller='map']"
    assert_selector "dialog[open] .form-sheet-foot" # …and the actions come back with it

    # "Back to details" is the ONLY way back: the header used to reveal a second
    # back arrow while the pane was up, which read as two competing controls.
    within("dialog[open]") { first("[data-sheet-gallery-target='thumb']").click }
    assert_selector "dialog[open] [data-sheet-gallery-target='image']"
    assert_equal 1, all("dialog[open] .form-sheet-body button", text: /Back/i, visible: :all).size
    assert_no_selector "dialog[open] .form-sheet-head button[aria-label='Back']", visible: :all
    within("dialog[open]") { click_button "Back to details" }
    assert_selector "dialog[open] [data-controller='map']"

    # Esc in the photo pane steps back to the detail rather than closing the sheet.
    within("dialog[open]") { first("[data-sheet-gallery-target='thumb']").click }
    assert_selector "dialog[open] [data-sheet-gallery-target='image']"
    find("body").send_keys :escape
    assert_selector "dialog[open] [data-controller='map']"
  end

  test "reacting from inside the sheet persists and refreshes the sheet and the card" do
    sign_in_as users(:bob)
    open_stay_sheet

    # The picker is collapsed to a one-line summary until React is pressed.
    within("dialog[open]") { assert_no_button "Cozy" }
    within("dialog[open]") { click_button "React" }
    # Each column says which polarity it is — the pairing must not read as arbitrary.
    within("dialog[open]") do
      assert_text "POSITIVE"
      assert_text "NEGATIVE"
    end
    within("dialog[open]") { click_button "Cozy" }

    # It stays open after picking, so a second thought is one tap away.
    assert_selector "dialog[open] [aria-label='Cozy'][aria-pressed='true']"
    assert_equal "cozy", @stay.reload.user_reaction(users(:bob))
  end

  test "a sheet shows no picker when the trip has reactions disabled" do
    @beach.update!(reactions_enabled: false)
    sign_in_as users(:bob)
    open_stay_sheet

    within("dialog[open]") do
      assert_no_button "Cozy"
      assert_no_button "React"
    end
  end

  test "a finished trip shows no picker in the sheet" do
    @beach.update!(status: :finished)
    sign_in_as users(:bob)
    open_stay_sheet

    within("dialog[open]") { assert_no_button "Cozy" }
  end
end
