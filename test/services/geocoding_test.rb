require "test_helper"

class GeocodingTest < ActiveSupport::TestCase
  test "the base contract must be implemented" do
    assert_raises(NotImplementedError) { Geocoding::Base.new.search("Rome") }
  end

  test "the stub echoes the query as a single result" do
    results = Geocoding::Stub.new.search("Rome")
    assert_equal 1, results.size
    assert_includes results.first.label, "Rome"
    assert_in_delta 41.9028, results.first.latitude, 0.001
  end

  test "the stub can be seeded with canned results and respects limit" do
    canned = [ Geocoding::Result.new(label: "A", latitude: 1, longitude: 2),
               Geocoding::Result.new(label: "B", latitude: 3, longitude: 4) ]
    assert_equal 1, Geocoding::Stub.new(results: canned).search("x", limit: 1).size
  end

  test "an empty query returns nothing" do
    assert_empty Geocoding::Stub.new.search("   ")
  end

  test "Geocoding.search delegates to the configured provider" do
    with_provider(Geocoding::Stub.new(results: [ Geocoding::Result.new(label: "Z", latitude: 0, longitude: 0) ])) do
      assert_equal "Z", Geocoding.search("anything").first.label
    end
  end

  test "MapTiler maps GeoJSON features onto Results (center is lng,lat)" do
    body = { features: [ { place_name: "Rome, Italy", center: [ 12.4964, 41.9028 ] } ] }.to_json
    provider = Geocoding::Maptiler.new(api_key: "k", http: fake_http(body))
    result = provider.search("Rome").first
    assert_equal "Rome, Italy", result.label
    assert_in_delta 41.9028, result.latitude, 0.0001
    assert_in_delta 12.4964, result.longitude, 0.0001
  end

  test "MapTiler returns nothing without an API key and never raises on failure" do
    assert_empty Geocoding::Maptiler.new(api_key: "").search("Rome")
    assert_empty Geocoding::Maptiler.new(api_key: "k", http: raising_http).search("Rome")
  end

  test "Photon builds a labelled Result from a named POI feature (coords are lng,lat)" do
    body = { features: [ { geometry: { coordinates: [ 2.2945, 48.8584 ] },
                           properties: { name: "Eiffel Tower", city: "Paris", country: "France" } } ] }.to_json
    result = Geocoding::Photon.new(http: fake_http(body)).search("Eiffel Tower").first
    assert_equal "Eiffel Tower, Paris, France", result.label
    assert_in_delta 48.8584, result.latitude, 0.0001
    assert_in_delta 2.2945, result.longitude, 0.0001
  end

  test "Photon labels a plain address and never raises on failure" do
    body = { features: [ { geometry: { coordinates: [ 1, 2 ] },
                           properties: { housenumber: "5", street: "Main St", city: "Springfield" } } ] }.to_json
    assert_equal "5 Main St, Springfield", Geocoding::Photon.new(http: fake_http(body)).search("x").first.label
    assert_empty Geocoding::Photon.new(http: raising_http).search("x")
  end

  private

  def with_provider(provider)
    original = Geocoding.provider
    Geocoding.provider = provider
    yield
  ensure
    Geocoding.provider = original
  end

  # Mimics Net::HTTP.start(...) { |http| http.get(path) } → a successful response.
  def fake_http(body)
    response = Net::HTTPOK.new("1.1", "200", "OK")
    response.instance_variable_set(:@read, true)
    response.define_singleton_method(:body) { body }
    conn = Object.new
    conn.define_singleton_method(:get) { |*| response }
    http = Object.new
    http.define_singleton_method(:start) { |*, **, &blk| blk.call(conn) }
    http
  end

  def raising_http
    http = Object.new
    http.define_singleton_method(:start) { |*, **| raise "boom" }
    http
  end
end
