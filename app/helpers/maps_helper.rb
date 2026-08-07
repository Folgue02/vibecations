module MapsHelper
  # The tile source. Centralised here so switching providers (MapTiler → OSM →
  # …) is a one-place change, mirroring the geocoding abstraction. The key is
  # client-side for tiles (normal for MapTiler — lock it to your domain in their
  # dashboard); geocoding stays server-side behind the /geocode proxy.
  def map_tile_url
    "https://api.maptiler.com/maps/streets-v2/{z}/{x}/{y}.png?key=#{ENV['MAPTILER_API_KEY']}"
  end

  def map_attribution
    '&copy; <a href="https://www.maptiler.com/">MapTiler</a> ' \
      '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors'
  end

  # Marker payloads for the map controller. Colour + emoji follow the card's
  # kind cues (green place, amber activity, indigo stay).
  def event_map_marker(event)
    { lat: event.latitude, lng: event.longitude, label: event.name, url: event_path(event),
      color: event.place? ? "#059669" : "#d97706", emoji: event.display_emoji }
  end

  def stay_map_marker(stay)
    { lat: stay.latitude, lng: stay.longitude, label: stay.name, url: stay_path(stay),
      color: "#4f46e5", emoji: "🛏️" }
  end
end
