class GeocodeController < ApplicationController
  # Autocomplete proxy for the location fields. Keeps the provider's API key
  # server-side, caches repeated lookups, and (via the inherited
  # authenticate_user!) is only reachable by signed-in users.
  def index
    query = params[:q].to_s.strip
    results =
      if query.length < 2
        []
      else
        Rails.cache.fetch([ "geocode", query.downcase ], expires_in: 1.day) do
          Geocoding.search(query).map(&:as_json)
        end
      end

    render json: results
  end

  # What is at this point. Only ever used to *offer* a name for a dropped pin —
  # the picker shows it as a chip you accept, and never writes it into the field
  # on its own (see docs/LOCATION_PICKER_PLAN.md).
  def show
    lat = params[:lat]
    lng = params[:lng]
    place =
      if lat.blank? || lng.blank?
        nil
      else
        # Rounded for the cache key: two pins a metre apart are the same street,
        # and an unrounded key would make the cache useless.
        Rails.cache.fetch([ "geocode-reverse", lat.to_f.round(4), lng.to_f.round(4) ], expires_in: 1.day) do
          Geocoding.reverse(lat, lng)&.as_json
        end
      end

    render json: place || {}
  end
end
