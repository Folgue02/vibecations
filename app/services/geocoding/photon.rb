require "net/http"

module Geocoding
  # Photon (https://photon.komoot.io) — an OpenStreetMap-based geocoder. Unlike
  # MapTiler's geocoder it indexes named POIs/landmarks (Sagrada Família, Central
  # Park…), which is what we want for itinerary planning. Free, no API key.
  # Returns GeoJSON whose geometry.coordinates is [lng, lat].
  class Photon < Base
    ENDPOINT = "https://photon.komoot.io/api".freeze
    OPEN_TIMEOUT = 3
    READ_TIMEOUT = 5

    def initialize(host: nil, language: "en", http: Net::HTTP)
      @endpoint = host ? "#{host.chomp('/')}/api" : ENDPOINT
      @language = language
      @http = http
    end

    def search(query, limit: 5)
      return [] if query.to_s.strip.empty?

      uri = build_uri(query, limit)
      response = @http.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                             open_timeout: OPEN_TIMEOUT, read_timeout: READ_TIMEOUT) do |http|
        http.get(uri.request_uri)
      end
      return [] unless response.is_a?(Net::HTTPSuccess)

      parse(response.body)
    rescue StandardError => e
      Rails.logger.warn("[Geocoding::Photon] #{e.class}: #{e.message}")
      []
    end

    # Photon answers /reverse with the same GeoJSON shape as /api, so the parsing
    # and the labelling are shared. Returns the nearest *named* thing, which for a
    # dropped pin is usually a street — hence "Nearest street" in the interface,
    # rather than pretending it is the name of the place.
    def reverse(latitude, longitude)
      return nil if latitude.blank? || longitude.blank?

      uri = URI("#{@endpoint.sub(%r{/api\z}, '')}/reverse")
      uri.query = URI.encode_www_form(lat: latitude, lon: longitude, limit: 1, lang: @language)
      response = @http.start(uri.host, uri.port, use_ssl: uri.scheme == "https",
                             open_timeout: OPEN_TIMEOUT, read_timeout: READ_TIMEOUT) do |http|
        http.get(uri.request_uri)
      end
      return nil unless response.is_a?(Net::HTTPSuccess)

      parse(response.body).first
    rescue StandardError => e
      Rails.logger.warn("[Geocoding::Photon] reverse #{e.class}: #{e.message}")
      nil
    end

    private

    def build_uri(query, limit)
      uri = URI("#{@endpoint}/")
      uri.query = URI.encode_www_form(q: query.strip, limit: limit, lang: @language)
      uri
    end

    def parse(body)
      Array(JSON.parse(body)["features"]).filter_map do |feature|
        lng, lat = feature.dig("geometry", "coordinates")
        next if lat.nil? || lng.nil?

        Result.new(label: label_for(feature["properties"] || {}), latitude: lat, longitude: lng)
      end
    end

    # A readable label: the feature's own name (or street address), followed by
    # up to two levels of place context, de-duplicated.
    def label_for(props)
      street = [ props["housenumber"], props["street"] ].compact.join(" ").presence
      primary = props["name"].presence || street || props["city"] || props["state"] || props["country"]
      context = [ props["city"], props["state"], props["country"] ].compact.reject { |c| c == primary }.uniq.first(2)
      [ primary, *context ].compact.join(", ")
    end
  end
end
