require "net/http"

module Geocoding
  # MapTiler forward-geocoding. Returns GeoJSON features whose `center` is
  # [lng, lat] and `place_name` is the human label.
  # Docs: https://docs.maptiler.com/cloud/api/geocoding/
  class Maptiler < Base
    ENDPOINT = "https://api.maptiler.com/geocoding".freeze
    OPEN_TIMEOUT = 3
    READ_TIMEOUT = 5

    def initialize(api_key:, http: Net::HTTP)
      @api_key = api_key
      @http = http
    end

    def search(query, limit: 5)
      return [] if query.to_s.strip.empty? || @api_key.blank?

      uri = build_uri(query, limit)
      response = @http.start(uri.host, uri.port, use_ssl: true,
                             open_timeout: OPEN_TIMEOUT, read_timeout: READ_TIMEOUT) do |http|
        http.get(uri.request_uri)
      end
      return [] unless response.is_a?(Net::HTTPSuccess)

      parse(response.body)
    rescue StandardError => e
      Rails.logger.warn("[Geocoding::Maptiler] #{e.class}: #{e.message}")
      []
    end

    private

    def build_uri(query, limit)
      uri = URI("#{ENDPOINT}/#{ERB::Util.url_encode(query.strip)}.json")
      uri.query = URI.encode_www_form(key: @api_key, limit: limit, autocomplete: true)
      uri
    end

    def parse(body)
      Array(JSON.parse(body)["features"]).filter_map do |feature|
        lng, lat = feature["center"]
        next if lat.nil? || lng.nil?

        Result.new(label: feature["place_name"], latitude: lat, longitude: lng)
      end
    end
  end
end
