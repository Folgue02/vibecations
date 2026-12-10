require "test_helper"

class MapsHelperTest < ActionView::TestCase
  # A timed place's pin line is composed by the events helper, so the two must be
  # loaded together here the way a view loads them.
  include EventsHelper

  test "directions_urls builds deep links for each app" do
    urls = directions_urls(41.9, 12.5)
    assert_equal "https://www.google.com/maps/dir/?api=1&destination=41.9,12.5", urls["G"]
    assert_equal "https://maps.apple.com/?daddr=41.9,12.5", urls["A"]
    assert_equal "https://waze.com/ul?ll=41.9,12.5&navigate=yes", urls["W"]
  end

  test "directions_urls renders DB BigDecimal coordinates as plain decimals" do
    urls = directions_urls(BigDecimal("41.890000"), BigDecimal("12.490000"))
    assert_equal "https://www.google.com/maps/dir/?api=1&destination=41.89,12.49", urls["G"]
  end

  test "directions_urls is empty without coordinates" do
    assert_empty directions_urls(nil, 12.5)
    assert_empty directions_urls(41.9, nil)
  end
  # ---- The Map tab's intervals -------------------------------------------

  test "an end-of-day boundary does not spill into the next day" do
    day = Time.zone.parse("2026-08-04 00:00")

    # `(t.to_f * 1000)` cannot hold 23:59:59.999999999 at epoch magnitude — it
    # rounds up to the next whole second, i.e. midnight the next day, and every
    # span leaked a day forward. One millisecond decides whether a place that ends
    # on the 4th shows up in a filter on the 5th.
    assert_equal map_millis(day.end_of_day) + 1, map_millis(day.tomorrow.beginning_of_day)
    assert_equal 999, map_millis(day.end_of_day) % 1000
  end

  test "the scrubber's days tile the trip without gaps or overlaps" do
    vacation = vacations(:beach)
    home = TripHome.new(vacation: vacation, user: users(:alice), warnings: VacationWarnings.new(vacation))
    days = trip_map_days(home, [])

    assert_equal (vacation.end_date - vacation.start_date).to_i + 1, days.size
    days.each_cons(2) do |a, b|
      assert_equal a[:to] + 1, b[:from], "#{a[:label]} must hand straight over to #{b[:label]}"
    end
  end
  test "the basemap style follows the reader's theme" do
    dark = users(:alice).tap { |u| u.theme = "deep_sea" }
    light = users(:bob).tap { |u| u.theme = "sakura" }

    # Only with tiles deliberately live is there a style in the URL at all.
    with_env("MAPTILER_API_KEY" => "a-real-looking-key", "MAP_TILES" => "live") do
      assert_match(/streets-v2-dark/, map_tile_url(dark))
      assert_match(%r{maps/streets-v2/}, map_tile_url(light))
      # Nobody signed out ever sees a map, but don't assume a theme either.
      assert_match(%r{maps/streets-v2/}, map_tile_url(nil))
    end
  end

  test "a timed place's pin shows its hours, not just its day" do
    trip = vacations(:beach)
    place = trip.events.create!(name: "Frankfurt", kind: :place, status: :confirmed,
      created_by: trip.author, latitude: 50.11, longitude: 8.68,
      starts_at: Time.zone.parse("2026-08-03 09:00"), ends_at: Time.zone.parse("2026-08-03 18:00"))
    point = TripHome::MapPoint.new(kind: :place, subject: place, name: place.name, from: place.starts_at, to: place.ends_at,
                         lat: place.latitude, lng: place.longitude)

    assert_match "09:00", pin_when(point)
    assert_match "18:00", pin_when(point)
    assert_match "09:00", map_point_subtitle(point)
  end

  # This test exists because its absence cost real money: a suite that renders
  # maps against the live tile API burned ~75,000 billed requests and exhausted a
  # month's quota in a day. Every map in a test must render a blank tile.
  test "tests never fetch a real map tile" do
    with_env("MAPTILER_API_KEY" => "a-real-looking-key", "MAP_TILES" => nil) do
      assert_equal MapsHelper::BLANK_TILE, map_tile_url(users(:alice))
      assert_predicate self, :stub_tiles?
    end
  end

  test "a key-less environment stubs tiles regardless of MAP_TILES" do
    with_env("MAPTILER_API_KEY" => nil, "MAP_TILES" => "live") do
      assert_equal MapsHelper::BLANK_TILE, map_tile_url(users(:alice))
    end
  end

  test "MAP_TILES=live is the deliberate way to fetch real tiles" do
    with_env("MAPTILER_API_KEY" => "a-real-looking-key", "MAP_TILES" => "live") do
      assert_match %r{api\.maptiler\.com}, map_tile_url(users(:alice))
    end
  end

  def with_env(values)
    previous = values.keys.index_with { |key| ENV[key] }
    values.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
    yield
  ensure
    previous.each { |key, value| value.nil? ? ENV.delete(key) : ENV[key] = value }
  end
end
