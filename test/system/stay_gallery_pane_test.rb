require "application_system_test_case"

# The stay's photos live in the detail sheet, which is itself a <dialog>: tapping
# a thumbnail swaps the sheet's body for a photo pane rather than opening a
# lightbox on top of it (there is no standalone stay page any more).
class StayGalleryPaneTest < ApplicationSystemTestCase
  test "tapping a gallery photo swaps the sheet body for the photo pane and pages through it" do
    beach = vacations(:beach)
    stay = beach.stays.create!(name: "Seaside Villa", start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 3))
    stay.cover_photo.attach(io: File.open(Rails.root.join("test/fixtures/files/sample.png")),
                            filename: "cover.png", content_type: "image/png")
    2.times do |i|
      stay.photos.attach(io: File.open(Rails.root.join("test/fixtures/files/sample.png")),
                         filename: "photo#{i}.png", content_type: "image/png")
    end
    sign_in_as users(:bob)

    # Deep link: the trip page with the stay's sheet already open.
    visit stay_path(stay)
    assert_selector "dialog[open]"
    assert_selector "dialog[open] .form-sheet-foot", visible: true # the action row

    # Open the first gallery photo — cover + 2 extras.
    first("[data-sheet-gallery-target='thumb']").click
    assert_selector "dialog[open] [data-sheet-gallery-target='image'][data-index='0']"
    assert_selector "dialog[open] [data-sheet-gallery-target='position']", text: "1/3"
    assert_no_selector "dialog[open] .form-sheet-foot", visible: true # actions belong to the stay, not the photo

    # Arrow forward, then back.
    within("dialog[open]") { find("button[aria-label='Next photo']").click }
    assert_selector "dialog[open] [data-sheet-gallery-target='image'][data-index='1']"
    within("dialog[open]") { find("button[aria-label='Previous photo']").click }
    assert_selector "dialog[open] [data-sheet-gallery-target='image'][data-index='0']"

    # Back returns to the detail, and does not close the sheet.
    within("dialog[open]") { click_button "Back to details" }
    assert_selector "dialog[open] .form-sheet-foot", visible: true
    assert_text "Seaside Villa"
  end
end
