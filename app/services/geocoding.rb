# Provider-agnostic geocoding. The rest of the app calls Geocoding.search(...)
# and never names a concrete provider; the active implementation is chosen in
# config/initializers/geocoding.rb. Swap providers there (or inject one in a
# test via `Geocoding.provider = ...`).
module Geocoding
  mattr_accessor :provider

  # @return [Array<Geocoding::Result>]
  def self.search(query, limit: 5)
    provider.search(query, limit: limit)
  end
end
