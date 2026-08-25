module Geocoding
  # The contract every geocoding provider implements. Swapping providers
  # (MapTiler → Photon → Google → …) means adding a subclass and pointing config
  # at it; nothing else in the app changes. See Geocoding.provider.
  class Base
    # Forward-geocode a free-text query into ordered place suggestions.
    # @param query [String]
    # @param limit [Integer]
    # @return [Array<Geocoding::Result>]
    def search(query, limit: 5)
      raise NotImplementedError, "#{self.class} must implement #search"
    end

    # Reverse-geocode a point into the nearest named thing.
    # @return [Geocoding::Result, nil] nil when the provider has nothing to say,
    #   which is a normal answer for the middle of a field or the sea.
    def reverse(latitude, longitude)
      raise NotImplementedError, "#{self.class} must implement #reverse"
    end
  end
end
