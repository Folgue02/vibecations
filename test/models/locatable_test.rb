require "test_helper"

class LocatableTest < ActiveSupport::TestCase
  setup { @vacation = vacations(:beach) }

  test "located? is true only when both coordinates are present" do
    event = @vacation.events.build(name: "X", kind: :activity)
    assert_not event.located?
    event.latitude = 41.9
    assert_not event.located?, "needs both"
    event.longitude = 12.5
    assert event.located?
    assert_equal [ 41.9, 12.5 ], event.coordinates
  end

  test "the located scope returns only geolocated records" do
    here = @vacation.events.create!(name: "Here", kind: :activity, latitude: 41.9, longitude: 12.5)
    @vacation.events.create!(name: "Nowhere", kind: :activity)
    assert_includes @vacation.events.located, here
    assert_equal 1, @vacation.events.located.count
  end

  test "stays are locatable too" do
    stay = @vacation.stays.build(name: "Hotel", start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 2))
    assert_not stay.located?
    stay.assign_attributes(latitude: 1, longitude: 2)
    assert stay.located?
  end
end
