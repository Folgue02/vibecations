require "application_system_test_case"

class StayPhotosCropTest < ApplicationSystemTestCase
  # The form itself is a dialog now, so the cropper — a dialog inside it — has to
  # be addressed precisely; a bare "dialog[open]" matches both.
  CROPPER = "dialog[data-crop-upload-target='dialog'][open]".freeze

  test "several stay photos are each cropped, then uploaded as webp" do
    beach = vacations(:beach)
    stay = beach.stays.create!(name: "Seaside Villa", start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 3))
    sign_in_as users(:bob) # guide

    visit edit_stay_path(stay)
    # The form is an overlay, and attach_file's make_visible finds hidden fields:
    # without waiting for the dialog to open it styles an input whose ancestor is
    # still display:none, and fails.
    assert_selector "dialog[open]"
    path = Rails.root.join("test/fixtures/files/sample.png")
    attach_file "stay[photos][]", [ path, path ], make_visible: true

    # The cropper opens once per photo; confirm each.
    2.times do
      assert_selector "#{CROPPER} .cropper-container"
      within(CROPPER) { click_button "Use photo" }
    end
    assert_selector "[data-crop-upload-target='preview'] img", count: 2

    click_button "Save stay"
    assert_text "Stay updated" # wait for redirect before hitting the DB

    stay.reload
    assert_equal 2, stay.photos.count
    assert stay.photos.all? { |p| p.blob.content_type == "image/webp" }
  end

  test "photos added across separate browses accumulate instead of replacing" do
    beach = vacations(:beach)
    stay = beach.stays.create!(name: "Seaside Villa", start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 3))
    sign_in_as users(:bob)

    visit edit_stay_path(stay)
    # The form is an overlay, and attach_file's make_visible finds hidden fields:
    # without waiting for the dialog to open it styles an input whose ancestor is
    # still display:none, and fails.
    assert_selector "dialog[open]"
    one = Rails.root.join("test/fixtures/files/sample.png")
    two = Rails.root.join("test/fixtures/files/sample2.png")

    # First browse: pick and crop one photo.
    attach_file "stay[photos][]", one, make_visible: true
    assert_selector "#{CROPPER} .cropper-container"
    within(CROPPER) { click_button "Use photo" }
    assert_selector "[data-crop-upload-target='preview'] img", count: 1

    # Second browse: the earlier photo must survive, not be replaced.
    attach_file "stay[photos][]", two, make_visible: true
    assert_selector "#{CROPPER} .cropper-container"
    within(CROPPER) { click_button "Use photo" }
    assert_selector "[data-crop-upload-target='preview'] img", count: 2

    click_button "Save stay"
    assert_text "Stay updated"

    stay.reload
    assert_equal 2, stay.photos.count
  end

  test "a pending photo can be removed before saving" do
    beach = vacations(:beach)
    stay = beach.stays.create!(name: "Seaside Villa", start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 3))
    sign_in_as users(:bob)

    visit edit_stay_path(stay)
    # The form is an overlay, and attach_file's make_visible finds hidden fields:
    # without waiting for the dialog to open it styles an input whose ancestor is
    # still display:none, and fails.
    assert_selector "dialog[open]"
    attach_file "stay[photos][]", Rails.root.join("test/fixtures/files/sample.png"), make_visible: true
    within(CROPPER) { click_button "Use photo" }
    attach_file "stay[photos][]", Rails.root.join("test/fixtures/files/sample2.png"), make_visible: true
    within(CROPPER) { click_button "Use photo" }
    assert_selector "[data-crop-upload-target='preview'] img", count: 2

    within "[data-crop-upload-target='preview']" do
      first("button[title='Remove this photo']").click
    end
    assert_selector "[data-crop-upload-target='preview'] img", count: 1

    click_button "Save stay"
    assert_text "Stay updated"

    stay.reload
    assert_equal 1, stay.photos.count
  end

  test "Esc in the cropper cancels the crop, not the form around it" do
    # The cropper's dialog sits INSIDE the form's dialog when the form is an
    # overlay; letting Escape through closed both and discarded everything typed.
    stay = vacations(:beach).stays.create!(name: "Villa", created_by: users(:alice),
                                           start_date: Date.new(2026, 8, 3),
                                           end_date: Date.new(2026, 8, 6))
    sign_in_as users(:bob) # guide

    visit edit_stay_path(stay)
    assert_selector "dialog[open]"
    fill_in "Name", with: "Typed but unsaved"
    attach_file "stay[photos][]", Rails.root.join("test/fixtures/files/sample.png"), make_visible: true
    assert_selector "dialog[data-crop-upload-target='dialog'][open]"

    find("body").send_keys :escape

    assert_no_selector "dialog[data-crop-upload-target='dialog'][open]", visible: :all
    assert_selector "dialog.form-modal[open]", visible: :all
    assert_equal "Typed but unsaved",
                 page.evaluate_script("document.querySelector(\"input[name='stay[name]']\").value")
  end
end
