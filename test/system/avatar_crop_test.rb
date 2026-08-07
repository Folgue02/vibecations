require "application_system_test_case"

class AvatarCropTest < ApplicationSystemTestCase
  test "picking an avatar opens the cropper and uploads a webp" do
    alice = users(:alice)
    sign_in_as alice
    visit profile_settings_path

    attach_file "user[avatar]", Rails.root.join("test/fixtures/files/sample.png"), make_visible: true
    assert_selector "dialog[open] .cropper-container"   # Cropper.js initialised
    within "dialog[open]" do
      click_button "Use photo"
    end
    assert_selector "[data-crop-upload-target='preview'] img" # cropped result is ready

    click_button "Save changes"
    assert_text "Profile updated"

    alice.reload
    assert alice.avatar.attached?, "avatar should be attached"
    assert_equal "image/webp", alice.avatar.blob.content_type
  end
end
