require "test_helper"

class EventTest < ActiveSupport::TestCase
  setup do
    @vacation = vacations(:beach)
  end

  test "requires a name" do
    event = @vacation.events.build(kind: :activity)
    assert_not event.valid?
    assert_includes event.errors[:name], "can't be blank"
  end

  test "expected price cannot be negative" do
    event = @vacation.events.build(name: "Museum", kind: :place, expected_price: -5)
    assert_not event.valid?
    assert_includes event.errors[:expected_price], "must be greater than or equal to 0"
  end

  test "allows a nil expected price" do
    event = @vacation.events.build(name: "Free walk", kind: :activity, expected_price: nil)
    assert event.valid?
  end
end
