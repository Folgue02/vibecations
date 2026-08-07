require "test_helper"

class ImageValidatableTest < ActiveSupport::TestCase
  test "accepts a valid image type on an avatar" do
    user = users(:alice)
    user.avatar.attach(io: StringIO.new("png-bytes"), filename: "a.png", content_type: "image/png")
    assert user.valid?, user.errors.full_messages.to_sentence
  end

  test "rejects a non-image avatar" do
    user = users(:alice)
    user.avatar.attach(io: StringIO.new("hello"), filename: "note.txt", content_type: "text/plain")
    assert_not user.valid?
    assert_match(/PNG, JPEG, WebP or GIF/, user.errors[:avatar].to_sentence)
  end

  test "rejects an oversized image" do
    user = users(:alice)
    big = "x" * (ImageValidatable::MAX_BYTES + 1)
    user.avatar.attach(io: StringIO.new(big), filename: "big.png", content_type: "image/png")
    assert_not user.valid?
    assert_match(/too large/, user.errors[:avatar].to_sentence)
  end

  test "validates every photo in a has_many attachment" do
    stay = vacations(:beach).stays.create!(name: "Hotel", start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 2))
    stay.photos.attach(io: StringIO.new("ok"), filename: "ok.jpg", content_type: "image/jpeg")
    stay.photos.attach(io: StringIO.new("bad"), filename: "bad.txt", content_type: "text/plain")
    assert_not stay.valid?
    assert stay.errors[:photos].any?
  end
end
