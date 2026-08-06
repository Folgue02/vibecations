# Selects the geocoding provider (see app/services/geocoding). Override with the
# GEOCODING_PROVIDER env var; defaults to MapTiler, except tests use the
# network-free stub. Runs in a to_prepare hook so it survives code reloads and
# can safely reference the autoloaded provider classes.
Rails.application.config.to_prepare do
  Geocoding.provider =
    case ENV.fetch("GEOCODING_PROVIDER", Rails.env.test? ? "stub" : "maptiler")
    when "stub"
      Geocoding::Stub.new
    when "maptiler"
      Geocoding::Maptiler.new(api_key: ENV["MAPTILER_API_KEY"].to_s)
    else
      raise "Unknown GEOCODING_PROVIDER: #{ENV['GEOCODING_PROVIDER'].inspect}"
    end
end
