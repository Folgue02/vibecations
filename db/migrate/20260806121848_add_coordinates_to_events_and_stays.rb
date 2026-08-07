class AddCoordinatesToEventsAndStays < ActiveRecord::Migration[8.1]
  # Coordinates for the map. Populated by geocoding the location/address text
  # (see Geocoding); nil until a place is resolved. decimal(10,6) covers the full
  # lat/lng range to ~0.1 m precision.
  def change
    add_column :events, :latitude, :decimal, precision: 10, scale: 6
    add_column :events, :longitude, :decimal, precision: 10, scale: 6
    add_column :stays, :latitude, :decimal, precision: 10, scale: 6
    add_column :stays, :longitude, :decimal, precision: 10, scale: 6
  end
end
