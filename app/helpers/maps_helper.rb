module MapsHelper
  # A 1×1 transparent PNG. Every map in a test renders ~16 tiles, and a suite that
  # fetches them is a suite that spends money: an unstubbed run once burned
  # ~75,000 requests and exhausted a month's quota in a day.
  BLANK_TILE = "data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJ" \
               "AAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==".freeze

  # The tile source. Centralised here so switching providers (MapTiler → OSM →
  # …) is a one-place change, mirroring the geocoding abstraction. The key is
  # client-side for tiles (normal for MapTiler — lock it to your domain in their
  # dashboard); geocoding stays server-side behind the /geocode proxy.
  # The basemap follows the reader's theme. A light map is a bright rectangle
  # inside a dark shell, which is the one part of the Map tab that never looked
  # like it belonged to the app. Signed-out readers never see a map, but default
  # to light rather than assuming.
  def map_tile_url(user = current_user)
    return BLANK_TILE if stub_tiles?

    style = user&.dark_theme? ? "streets-v2-dark" : "streets-v2"
    "https://api.maptiler.com/maps/#{style}/{z}/{x}/{y}.png?key=#{ENV['MAPTILER_API_KEY']}"
  end

  # Tiles are billed per request, so nothing but production asks for a real one.
  # `MAP_TILES=live` is the deliberate override, for capturing screenshots.
  def stub_tiles?
    return true if ENV["MAPTILER_API_KEY"].blank?

    Rails.env.test? && ENV["MAP_TILES"] != "live"
  end

  def map_attribution
    '&copy; <a href="https://www.maptiler.com/">MapTiler</a> ' \
      '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a> contributors'
  end

  # The Map tab's vocabulary: one entry per kind of thing that can be plotted.
  # `group` is what the type filter toggles — arrivals and departures are one
  # "Travel" chip, because nobody wants to hide landings but keep take-offs.
  #
  # The colours are the sanctioned theme-neutral exception (DESIGN_SYSTEM): they
  # must match the --kind-* tokens the legend and the event watermark read, since
  # a Leaflet pin cannot take a CSS variable.
  MAP_KINDS = {
    place: { group: "place", color: "#059669", emoji: "\u{1F3F3}\u{FE0F}", word: "place" },
    activity: { group: "activity", color: "#d97706", emoji: nil, word: "activity" },
    stay: { group: "stay", color: "#4f46e5", emoji: "\u{1F6CF}\u{FE0F}", word: "stay" },
    arrival: { group: "travel", color: "#0891b2", emoji: "\u{1F6EC}", word: "arrival" },
    departure: { group: "travel", color: "#0891b2", emoji: "\u{1F6EB}", word: "departure" }
  }.freeze

  # The four filter chips, in display order. Kept here beside MAP_KINDS so a new
  # kind cannot be added without deciding which chip owns it.
  MAP_GROUPS = [
    { key: "place", label: "Places", color: "#059669" },
    { key: "activity", label: "Activities", color: "#d97706" },
    { key: "stay", label: "Stays", color: "#4f46e5" },
    { key: "travel", label: "Travel", color: "#0891b2" }
  ].freeze

  # A TripHome::MapPoint as the marker payload the map controller consumes. The
  # interval travels as **epoch milliseconds** so the filter is integer comparison
  # in the browser — it asks one question of all four kinds, "does [from, to]
  # overlap the selected window?", and never parses a date.
  def trip_map_marker(point)
    kind = MAP_KINDS.fetch(point.kind)
    { lat: point.lat, lng: point.lng, label: point.name, kind: point.kind.to_s,
      group: kind[:group], word: kind[:word], color: kind[:color],
      emoji: map_point_emoji(point, kind), sub: map_point_subtitle(point),
      url: map_point_url(point),
      from: map_millis(point.from), to: map_millis(point.to),
      route: route_point?(point),
      # The popup is rendered here, not assembled in JS: it is a card with four
      # shapes, a menu and a photo, and string-building that in the browser means
      # escaping by hand and re-implementing the app's wording. `row` is the same
      # thing one line high, for when several pins share an address.
      popup: render("maps/pin_popup", point: point).to_s,
      row: render("maps/pin_row", point: point).to_s,
      directions: marker_directions(point.lat, point.lng) }
  end

  # Marker payloads for the map controller. Colour + emoji follow the card's
  # kind cues (green place, amber activity, indigo stay).
  def event_map_marker(event)
    { lat: event.latitude, lng: event.longitude, label: event.name, url: event_path(event),
      # Keep in sync with --kind-place / --kind-activity in application.css (the
      # legend and the event watermark read from those tokens).
      color: event.place? ? "#059669" : "#d97706", emoji: event.display_emoji,
      directions: marker_directions(event.latitude, event.longitude) }
  end

  # A travel plan's arrival or departure leg (+leg+ is :arrival or :departure).
  def travel_map_marker(plan, leg)
    lat = plan.public_send("#{leg}_latitude")
    lng = plan.public_send("#{leg}_longitude")
    { lat: lat, lng: lng, color: "#0ea5e9", emoji: leg == :arrival ? "🛬" : "🛫",
      label: plan.public_send("#{leg}_place").presence || leg.to_s.capitalize,
      directions: marker_directions(lat, lng) }
  end

  def stay_map_marker(stay)
    { lat: stay.latitude, lng: stay.longitude, label: stay.name, url: stay_path(stay),
      color: "#4f46e5", emoji: "🛏️", directions: marker_directions(stay.latitude, stay.longitude) }
  end

  # Where a picker's map opens when nothing is pinned yet. The trip's own centre
  # of gravity: whatever it has already pinned, else nothing (the picker then
  # opens on the world and waits for a search).
  def trip_map_anchor(vacation)
    point = vacation.stays.detect(&:located?) || vacation.events.detect(&:located?)
    return nil unless point

    [ point.latitude.to_f, point.longitude.to_f ]
  end

  # The points the map physically cannot draw: in the trip, in the filter, but
  # with no coordinates. The list admits them; only their group and interval are
  # needed, since all the list says about them is how many there are.
  def unplotted_map_points(points)
    points.reject { |p| p.lat.present? && p.lng.present? }
          .map { |p| { group: MAP_KINDS.fetch(p.kind)[:group], from: map_millis(p.from), to: map_millis(p.to) } }
  end

  # The scrubber's cells: one per day of the trip, each carrying its own epoch
  # boundaries and up to three dots for the kinds that overlap it.
  #
  # The boundaries are computed **here**, not in the browser. The client only ever
  # adds a minute offset to a number it was given — no client-side date parsing,
  # which is exactly how the chat day dividers once ended up a day out (see
  # UI_PATTERNS gotchas).
  # Epoch milliseconds, computed with integers.
  #
  # NOT `(time.to_f * 1000)`: `end_of_day` is 23:59:59.999999999, and a Float has
  # nowhere near the precision to hold that at epoch magnitude — it rounds to the
  # next whole second, i.e. **midnight the following day**. Every span then leaked
  # a day forward, and a filter on Aug 5 still showed a place that ended on the
  # 4th. Measured, not guessed: the marker came back `to=2026-08-05T00:00:00Z`.
  def map_millis(time)
    time.to_i * 1000 + (time.usec / 1000)
  end

  def trip_map_days(home, points)
    home.strip_days.map do |day|
      from = day.date.beginning_of_day
      to = day.date.end_of_day
      overlapping = points.select { |p| p.from <= to && p.to >= from }
      { day: day, label: day.date.strftime("%b %-d"), number: day.date.day,
        from: map_millis(from), to: map_millis(to),
        month: (day.date.strftime("%b").upcase if day.month_start?),
        dots: overlapping.map { |p| MAP_KINDS.fetch(p.kind)[:group] }.uniq.first(3) }
    end
  end

  # Whether this point is a stop on a day's route. Only *moments* qualify —
  # timed activities and travel legs. A place or a stay is a span you are inside
  # for days, not somewhere you travel to at a time, and threading a line through
  # them would draw a journey nobody makes.
  def route_point?(point)
    return true if %i[arrival departure].include?(point.kind)

    point.kind == :activity && !point.subject.all_day?
  end

  # An activity keeps whatever emoji its author gave it; the other kinds have one
  # each, since there is nothing to personalise.
  # A place shows the emoji it was given, exactly as its card does, falling back
  # to the same flag Event#display_emoji uses. MAP_KINDS' own place emoji is a
  # *white* flag, which is legible on a coloured pin and invisible on the popup's
  # pale tile — one default, and it belongs to the model.
  def map_point_emoji(point, kind)
    return point.subject.display_emoji if [ :activity, :place ].include?(point.kind)

    kind[:emoji]
  end

  # An activity's own schedule line, which already knows about all-day, open
  # ends and durations — one path, so the popup cannot disagree with the sheet.
  # A time nobody set says so: a blank line reads as a rendering fault.
  def activity_pin_when(event, short: false)
    line = event_schedule(event)
    return "#{event.starts_at.to_date.strftime('%b %-d')} · time not set" if line.blank?
    return line unless short

    line.split(" · ").first
  end

  def pin_day_span(point, short: false)
    first = point.from.to_date
    last = point.to.to_date
    span = first == last ? first.strftime("%b %-d") : "#{first.strftime('%b %-d')} – #{last.strftime('%b %-d')}"
    return span if short

    "#{span} · #{pluralize((last - first).to_i + 1, 'day')}"
  end

  def pin_leg_when(point)
    plan = point.subject
    leg = point.kind == :arrival ? :arrival : :departure
    on = plan.public_send(:"#{leg}_on")
    at = plan.public_send(:"#{leg}_time")
    return "#{on.strftime('%b %-d')}, #{at.strftime('%H:%M')}" if at.present?

    "#{on.strftime('%b %-d')} · time not set"
  end

  def pin_place_facts(place)
    activities = place.children.count { |child| child.confirmed? }
    return [] if activities.zero?

    [ { text: pluralize(activities, "activity") } ]
  end

  def pin_activity_facts(event)
    facts = []
    cost = event.cost_lines_total
    facts << { text: money(cost), strong: true } if cost.positive?
    Event::REACTIONS.each_key do |key|
      count = event.reactions.count { |r| r.reaction == key.to_s }
      next if count.zero?

      facts << { text: "#{Event.reaction_meta(key)[:emoji]} #{count}" }
    end
    facts
  end

  def pin_stay_facts(stay)
    total = stay.total_cost
    return [] if total.blank? || total.zero?

    [ { text: "#{money(total)} total", strong: true } ]
  end

  # Whose leg it is, and how they travel. The person comes first: a pin at an
  # airport is only meaningful once you know who is standing in it.
  def pin_travel_facts(point)
    plan = point.subject
    leg = point.kind == :arrival ? :arrival : :departure
    facts = [ { text: plan.user.display_name, avatar: plan.user } ]
    chip = travel_mode_chip(plan, leg)
    facts << { text: chip[:text], strong: true } if chip
    facts
  end

  def map_point_url(point)
    case point.kind
    when :place, :activity then event_path(point.subject)
    when :stay then stay_path(point.subject)
    else travel_plan_path(point.subject)
    end
  end

  # What the popup calls this pin. For everything but travel it is the thing's
  # own name; a leg is titled by *where* it lands or leaves from, because that is
  # what the pin is stuck in — whose leg it is arrives in the facts row, where
  # the avatar can carry it. Falls back to the list's wording ("Bob arrives")
  # when no place was given.
  def pin_title(point)
    return point.name unless [ :arrival, :departure ].include?(point.kind)

    leg = point.kind == :arrival ? :arrival : :departure
    point.subject.public_send(:"#{leg}_place").presence || point.name
  end

  # The kind, and the context that makes it make sense: an activity says which
  # place it sits in, a travel leg says which direction it is. Always beside the
  # colour, never replaced by it.
  def pin_kind_label(point)
    case point.kind
    when :activity
      parent = point.subject.parent
      parent ? "Activity · in #{parent.name}" : "Activity"
    when :arrival then "Travel · arrival"
    when :departure then "Travel · departure"
    else point.kind.to_s.capitalize
    end
  end

  # "When", in the terms the kind is measured in — days for a place, hours for an
  # activity, nights for a stay, a moment for a leg. Always present: a thing with
  # no time still says so, because a missing line reads as a rendering fault.
  def pin_when(point, short: false)
    subject = point.subject
    case point.kind
    # A place is usually measured in days, but it can carry times ("Frankfurt,
    # 09:00 – 18:00") — and then the day span alone would drop the only detail
    # that distinguishes it from the day around it.
    when :place then subject.all_day? ? pin_day_span(point, short: short) : activity_pin_when(subject, short: short)
    when :stay then "#{pin_day_span(point, short: true)} · #{pluralize(subject.nights, 'night')}"
    when :activity then activity_pin_when(subject, short: short)
    else pin_leg_when(point)
    end
  end

  # The facts row: whatever this kind happens to know. Empty is normal — most
  # things have no cost, no reactions and no photo — and an empty row is not
  # rendered rather than rendered blank.
  def pin_facts(point)
    subject = point.subject
    case point.kind
    when :place then pin_place_facts(subject)
    when :activity then pin_activity_facts(subject)
    when :stay then pin_stay_facts(subject)
    else pin_travel_facts(point)
    end
  end

  # The one line under a name in the popup and the list: when this thing is, in
  # the terms its own kind is measured in.
  def map_point_subtitle(point)
    day = point.from.to_date
    case point.kind
    when :place
      point.subject.all_day? ? "#{day.strftime('%b %-d')} – #{point.to.to_date.strftime('%b %-d')} · place"
                             : "#{day.strftime('%b %-d')} · #{point.from.strftime('%H:%M')} · place"
    when :stay then "#{day.strftime('%b %-d')} – #{point.to.to_date.strftime('%b %-d')} · #{pluralize(point.subject.nights, 'night')}"
    when :activity then point.subject.all_day? ? "#{day.strftime('%b %-d')} · all day" : "#{day.strftime('%b %-d')} · #{point.from.strftime('%H:%M')}"
    else "#{day.strftime('%b %-d')} · #{point.from.strftime('%H:%M')}"
    end
  end

  # The directions chips (same partial the cards use) as an HTML string, for
  # embedding in a Leaflet popup. nil when there are no coordinates.
  def marker_directions(lat, lng)
    return nil if lat.blank? || lng.blank?

    render("maps/directions", lat: lat, lng: lng).to_s
  end

  # External map apps we can hand a destination to, in display order. Each carries
  # a monochrome glyph (rendered with currentColor, so it themes correctly — see
  # maps/_directions). Google Maps & Waze are Simple Icons (CC0); Apple Maps has no
  # freely-usable mark, so it uses a neutral folded-map glyph.
  DIRECTIONS_APPS = [
    { key: "G", name: "Google Maps", box: "0 0 24 24",
      path: %(<path d="M19.527 4.799c1.212 2.608.937 5.678-.405 8.173-1.101 2.047-2.744 3.74-4.098 5.614-.619.858-1.244 1.75-1.669 2.727-.141.325-.263.658-.383.992-.121.333-.224.673-.34 1.008-.109.314-.236.684-.627.687h-.007c-.466-.001-.579-.53-.695-.887-.284-.874-.581-1.713-1.019-2.525-.51-.944-1.145-1.817-1.79-2.671L19.527 4.799zM8.545 7.705l-3.959 4.707c.724 1.54 1.821 2.863 2.871 4.18.247.31.494.622.737.936l4.984-5.925-.029.01c-1.741.601-3.691-.291-4.392-1.987a3.377 3.377 0 0 1-.209-.716c-.063-.437-.077-.761-.004-1.198l.001-.007zM5.492 3.149l-.003.004c-1.947 2.466-2.281 5.88-1.117 8.77l4.785-5.689-.058-.05-3.607-3.035zM14.661.436l-3.838 4.563a.295.295 0 0 1 .027-.01c1.6-.551 3.403.15 4.22 1.626.176.319.323.683.377 1.045.068.446.085.773.012 1.22l-.003.016 3.836-4.561A8.382 8.382 0 0 0 14.67.439l-.009-.003zM9.466 5.868L14.162.285l-.047-.012A8.31 8.31 0 0 0 11.986 0a8.439 8.439 0 0 0-6.169 2.766l-.016.018 3.665 3.084z"/>) },
    { key: "A", name: "Apple Maps", box: "0 0 20 20",
      path: %(<path d="M12 1.586l-4 4v12.828l4-4V1.586zM3.707 3.293A1 1 0 002 4v10a1 1 0 00.293.707L6 18.414V5.586L3.707 3.293zM17.707 5.293L14 1.586v12.828l2.293 2.293A1 1 0 0018 16V6a1 1 0 00-.293-.707z"/>) },
    { key: "W", name: "Waze", box: "0 0 24 24",
      path: %(<path d="M13.218 0C9.915 0 6.835 1.49 4.723 4.148c-1.515 1.913-2.31 4.272-2.31 6.706v1.739c0 .894-.62 1.738-1.862 1.813-.298.025-.547.224-.547.522-.05.82.82 2.31 2.012 3.502.82.844 1.788 1.515 2.832 2.036a3 3 0 0 0 2.955 3.528 2.966 2.966 0 0 0 2.931-2.385h2.509c.323 1.689 2.086 2.856 3.974 2.21 1.64-.546 2.36-2.409 1.763-3.924a12.84 12.84 0 0 0 1.838-1.465 10.73 10.73 0 0 0 3.18-7.65c0-2.882-1.118-5.589-3.155-7.625A10.899 10.899 0 0 0 13.218 0zm0 1.217c2.558 0 4.967.994 6.78 2.807a9.525 9.525 0 0 1 2.807 6.78A9.526 9.526 0 0 1 20 17.585a9.647 9.647 0 0 1-6.78 2.807h-2.46a3.008 3.008 0 0 0-2.93-2.41 3.03 3.03 0 0 0-2.534 1.367v.024a8.945 8.945 0 0 1-2.41-1.788c-.844-.844-1.316-1.614-1.515-2.11a2.858 2.858 0 0 0 1.441-.846 2.959 2.959 0 0 0 .795-2.036v-1.789c0-2.11.696-4.197 2.012-5.861 1.863-2.385 4.62-3.726 7.6-3.726zm-2.41 5.986a1.192 1.192 0 0 0-1.191 1.192 1.192 1.192 0 0 0 1.192 1.193A1.192 1.192 0 0 0 12 8.395a1.192 1.192 0 0 0-1.192-1.192zm7.204 0a1.192 1.192 0 0 0-1.192 1.192 1.192 1.192 0 0 0 1.192 1.193 1.192 1.192 0 0 0 1.192-1.193 1.192 1.192 0 0 0-1.192-1.192zm-7.377 4.769a.596.596 0 0 0-.546.845 4.813 4.813 0 0 0 4.346 2.757 4.77 4.77 0 0 0 4.347-2.757.596.596 0 0 0-.547-.845h-.025a.561.561 0 0 0-.521.348 3.59 3.59 0 0 1-3.254 2.061 3.591 3.591 0 0 1-3.254-2.061.64.64 0 0 0-.546-.348z"/>) }
  ].freeze

  # Turn-by-turn directions deep-links to a set of coordinates, keyed by app
  # monogram. Empty when we don't have coordinates. Uses lat/lng (not a place
  # name), so the target is exact and doesn't depend on the app resolving text.
  def directions_urls(lat, lng)
    return {} if lat.blank? || lng.blank?

    # Coordinates are BigDecimal from the DB; interpolating that gives scientific
    # notation, so render as a plain decimal.
    dest = "#{lat.to_f},#{lng.to_f}"
    {
      "G" => "https://www.google.com/maps/dir/?api=1&destination=#{dest}",
      "A" => "https://maps.apple.com/?daddr=#{dest}",
      "W" => "https://waze.com/ul?ll=#{dest}&navigate=yes"
    }
  end
end
