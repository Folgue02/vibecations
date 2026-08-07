# Shared coordinate behaviour for things that can appear on the map (events,
# stays). Coordinates are filled in by geocoding the location/address text.
module Locatable
  extend ActiveSupport::Concern

  included do
    scope :located, -> { where.not(latitude: nil).where.not(longitude: nil) }
  end

  def located?
    latitude.present? && longitude.present?
  end

  def coordinates
    [ latitude, longitude ] if located?
  end
end
