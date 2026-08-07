require "application_system_test_case"

class StayGalleryLightboxTest < ApplicationSystemTestCase
  test "clicking a gallery photo opens a lightbox and the arrows page through it" do
    beach = vacations(:beach)
    stay = beach.stays.create!(name: "Seaside Villa", start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 3))
    stay.cover_photo.attach(io: File.open(Rails.root.join("test/fixtures/files/sample.png")),
                            filename: "cover.png", content_type: "image/png")
    2.times do |i|
      stay.photos.attach(io: File.open(Rails.root.join("test/fixtures/files/sample.png")),
                         filename: "photo#{i}.png", content_type: "image/png")
    end
    sign_in_as users(:bob)

    visit stay_path(stay)
    assert_no_selector "dialog[open]"

    # Open the first gallery photo.
    first("[data-lightbox-target='thumb']").click
    assert_selector "dialog[open] [data-lightbox-target='image'][data-index='0']"

    # Arrow forward to the next photo, then back.
    within("dialog[open]") { find("button[title='Next']").click }
    assert_selector "dialog[open] [data-lightbox-target='image'][data-index='1']"
    within("dialog[open]") { find("button[title='Previous']").click }
    assert_selector "dialog[open] [data-lightbox-target='image'][data-index='0']"

    within("dialog[open]") { find("button[title='Close']").click }
    assert_no_selector "dialog[open]"
  end
end
