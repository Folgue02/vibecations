require "application_system_test_case"

class StayPhotosCropTest < ApplicationSystemTestCase
  test "several stay photos are each cropped, then uploaded as webp" do
    beach = vacations(:beach)
    stay = beach.stays.create!(name: "Seaside Villa", start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 3))
    sign_in_as users(:bob) # guide

    visit edit_stay_path(stay)
    path = Rails.root.join("test/fixtures/files/sample.png")
    attach_file "stay[photos][]", [ path, path ], make_visible: true

    # The cropper opens once per photo; confirm each.
    2.times do
      assert_selector "dialog[open] .cropper-container"
      within("dialog[open]") { click_button "Use photo" }
    end
    assert_selector "[data-crop-upload-target='preview'] img", count: 2

    click_button "Save stay"
    assert_text "Stay updated" # wait for redirect before hitting the DB

    stay.reload
    assert_equal 2, stay.photos.count
    assert stay.photos.all? { |p| p.blob.content_type == "image/webp" }
  end
end
