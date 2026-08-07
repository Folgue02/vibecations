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
end
