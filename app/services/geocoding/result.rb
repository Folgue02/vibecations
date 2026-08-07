module Geocoding
  # A single place suggestion returned by a geocoding provider. Providers map
  # their own response shape onto this so the rest of the app is provider-blind.
  Result = Data.define(:label, :latitude, :longitude) do
    def as_json(*) = { label:, latitude:, longitude: }
  end
end
