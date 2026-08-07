module Geocoding
  # A deterministic, network-free provider for tests and for local development
  # without an API key. Echoes the query as a single result at a fixed point
  # (unless seeded with canned results).
  class Stub < Base
    def initialize(results: nil)
      @results = results
    end

    def search(query, limit: 5)
      return [] if query.to_s.strip.empty?
      return @results.first(limit) if @results

      [ Result.new(label: "#{query.strip} (stubbed)", latitude: 41.9028, longitude: 12.4964) ]
    end
  end
end
