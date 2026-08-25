# Regenerates public/emoji.json from the official Unicode emoji list.
#
# Run it when a new Unicode version lands (roughly yearly):
#
#     bin/rails emoji:build
#
# The output is committed, so nothing fetches anything at boot or at runtime —
# and the picker works with no network and no third-party dependency.
namespace :emoji do
  SOURCE = "https://unicode.org/Public/emoji/latest/emoji-test.txt".freeze
  OUTPUT = Rails.root.join("public/emoji.json")

  # Skin-tone modifiers. Every toned variant is listed separately upstream, which
  # would treble the file for five copies of the same picture; the base emoji is
  # what a picker offers.
  TONES = /[\u{1F3FB}-\u{1F3FF}]/

  desc "Rebuild public/emoji.json from #{SOURCE}"
  task build: :environment do
    require "net/http"
    require "json"

    # Net::HTTP hands back ASCII-8BIT; the file is UTF-8 and the patterns below
    # are too, so matching without this raises on the first emoji.
    body = Net::HTTP.get(URI(SOURCE)).force_encoding(Encoding::UTF_8)
    group = nil
    seen = {}

    body.each_line do |line|
      if (match = line.match(/^# group: (.+)$/))
        group = match[1].strip
        next
      end
      # e.g. "1F600 ; fully-qualified # 😀 E1.0 grinning face"
      match = line.match(/^[0-9A-F ]+;\s*fully-qualified\s*#\s(\S+)\sE[\d.]+\s(.+)$/)
      next unless match

      emoji, name = match[1], match[2].strip
      next if emoji.match?(TONES)
      next if seen.key?(emoji)

      seen[emoji] = { "e" => emoji, "n" => name, "g" => group }
    end

    # Grouped in CLDR order, which is the order every keyboard palette uses.
    grouped = seen.values.group_by { |entry| entry["g"] }
    payload = grouped.map do |name, entries|
      { "group" => name, "emoji" => entries.map { |e| [ e["e"], e["n"] ] } }
    end

    OUTPUT.write(JSON.generate(payload))
    puts "#{OUTPUT.relative_path_from(Rails.root)}: #{seen.size} emoji in #{grouped.size} groups, " \
         "#{(OUTPUT.size / 1024.0).round} KB"
  end
end
