module EventsHelper
  # The overlay spec (see shared/_modal_slot) for an event's detail sheet.
  def event_sheet_modal(event)
    {
      tab: "events",
      title: event.name,
      partial: "events/detail_compact", locals: { event: event },
      heading: { partial: "shared/sheet_heading", locals: {
        title: event.name, glyph: event.display_emoji, kind_line: event_kind_line(event),
        round: !event.place?, kind_token: event.place? ? "--kind-place" : "--kind-activity"
      } },
      footer: { partial: "events/detail_actions", locals: { event: event } }
    }
  end

  # The overlay spec for the add/suggest form. A tourist always suggests; a
  # manager suggests only when the "Suggest activity" entry point asked for it.
  def event_form_modal(vacation, event, suggest: nil)
    suggesting = !vacation.manages_events?(current_user) || suggest.present?
    {
      tab: "events",
      title: "#{suggesting ? 'Suggest' : 'Add'} #{event.place? ? 'a place' : 'an activity'}",
      partial: "events/new_body", locals: { vacation: vacation, event: event, suggesting: suggesting }
    }
  end

  # The overlay spec for the edit form.
  def event_edit_modal(event)
    { tab: "events", title: "Edit event", partial: "events/form", locals: { vacation: event.vacation, event: event } }
  end

  # Turbo-confirm text for removing an event. A place spells out that its
  # activities go with it (they cascade-delete); a suggestion says "withdraw".
  def event_delete_confirm(event)
    return event.place? ? "Withdraw this place and its activities?" : "Withdraw this suggestion?" if event.suggested?

    if event.place? && event.children.any?
      "Delete this place and its #{pluralize(event.children.size, 'activity')}?"
    elsif event.place?
      "Remove this place?"
    else
      "Remove this event?"
    end
  end

  # Human-readable schedule for an event, or nil when it has no start.
  # All-day events never show a time; timed events show start, end and duration.
  # The facts a sparse event is still missing, as chip labels for
  # shared/_sheet_add_chips. Each chip only opens the event's edit form.
  def event_missing_facts(event)
    labels = []
    labels << "Date" if event.starts_at.blank?
    labels << "Location" if event.location.blank? && !event.located?
    labels << "Cost" if event.cost_lines.none?
    labels << "Notes" if event.description.blank?
    labels
  end

  def event_schedule(event)
    return nil if event.starts_at.blank?

    event.all_day? ? all_day_schedule(event) : timed_schedule(event)
  end

  # The detail sheet's small-caps kind line: what this is, plus the context that
  # defines it — an activity's parent place, a place's date range. Replaces the
  # "Activity"/"Place" pill the sheet used to carry.
  def event_kind_line(event)
    if event.place?
      [ "Place", event_date_range(event) ].compact.join(" · ")
    else
      [ "Activity", ("in #{event.parent.name}" if event.parent) ].compact.join(" · ")
    end
  end

  # The muted second line under a place's name in the "Part of a place" selector:
  # when the place is, in the terms it is measured in — days when it has none,
  # the clock when it does.
  def place_option_when(place)
    return "No dates yet" if place.starts_at.blank?

    first = place.starts_at.to_date
    last = (place.ends_at || place.starts_at).to_date
    if place.all_day?
      return day_label(first) if first == last

      return "#{day_label(first)} – #{day_label(last)} · #{pluralize((last - first).to_i + 1, 'day')}"
    end
    return "#{day_label(first)} · #{clock(place.starts_at)}#{" – #{clock(place.ends_at)}" if place.ends_at}" if first == last

    "#{day_label(first)} · #{clock(place.starts_at)} → #{day_label(last)} · #{clock(place.ends_at)}"
  end

  # The scheduling window a place imposes on an activity grouped under it, as the
  # data attributes both the selector's rows and the hidden input carry. The
  # *hours* are only given when the place begins and ends on the same day —
  # across days they bound the first and last day rather than every one, which a
  # single min/max on a time input cannot say (the server checks that case).
  def place_bounds_data(place)
    return {} if place.nil? || place.starts_at.blank?

    last = (place.ends_at || place.starts_at).to_date
    timed = !place.all_day? && place.ends_at.present? && place.starts_at.to_date == last
    { start: place.starts_at.to_date.iso8601, end: last.iso8601,
      "start-time": (clock(place.starts_at) if timed),
      "end-time": (clock(place.ends_at) if timed) }.compact
  end

  # Compact day range for the kind line ("Aug 1 – Aug 3"), or nil when undated.
  def event_date_range(event)
    return nil if event.starts_at.blank?

    first = event.starts_at.to_date
    last = (event.ends_at || event.starts_at).to_date
    return first.strftime("%b %-d") if first == last

    "#{first.strftime('%b %-d')} – #{last.strftime('%b %-d')}"
  end

  # The schedule split in two for the sheet's facts card: a main line (dates and
  # times) and a muted sub-line (weekday and/or duration). nil when the event has
  # no start. The one-line `event_schedule` still serves the cards.
  def event_schedule_lines(event)
    return nil if event.starts_at.blank?

    event.all_day? ? all_day_schedule_lines(event) : timed_schedule_lines(event)
  end

  # Builds the rows for the events timeline from an ordered (starts_at ASC,
  # nulls last) event list. Rows are tagged:
  #   { type: :day, date: }       one per day that has events
  #   { type: :noon }             once per day, between its last morning (<12:00)
  #                               and first afternoon (>=12:00) timed event
  #   { type: :unscheduled }      header before events with no start
  #   { type: :event, event: }    an event
  def event_timeline_rows(events)
    rows = []
    current_day = nil
    saw_morning = false
    noon_placed = false
    unscheduled_started = false

    events.each do |event|
      if event.starts_at.nil?
        unless unscheduled_started
          rows << { type: :unscheduled }
          unscheduled_started = true
        end
        rows << { type: :event, event: event }
        next
      end

      day = event.starts_at.to_date
      if day != current_day
        rows << { type: :day, date: day }
        current_day = day
        saw_morning = false
        noon_placed = false
      end

      timed = !event.all_day?
      if timed && saw_morning && !noon_placed && event.starts_at.hour >= 12
        rows << { type: :noon }
        noon_placed = true
      end

      rows << { type: :event, event: event }
      saw_morning = true if timed && event.starts_at.hour < 12
    end

    rows
  end

  # Groups the flat timeline rows into collapsible sections — one per day, plus an
  # "unscheduled" bucket — each carrying its event/noon rows. Multi-day items are
  # filed under their start day (see event_timeline_rows), so each lands in one
  # section.
  def event_timeline_sections(events)
    sections = []
    current = nil
    event_timeline_rows(events).each do |row|
      case row[:type]
      when :day
        sections << (current = { type: :day, date: row[:date], rows: [] })
      when :unscheduled
        sections << (current = { type: :unscheduled, rows: [] })
      else
        current[:rows] << row
      end
    end
    sections
  end


  private

  def day_label(date) = date.strftime("%b %-d")
  def clock(time) = time.strftime("%H:%M")

  def all_day_schedule(event)
    start = event.starts_at.to_date
    span = event.day_span

    if span && span > 1
      "#{start.strftime('%b %-d')} – #{event.ends_at.to_date.strftime('%b %-d, %Y')} · #{span} days"
    else
      start.strftime("%b %-d, %Y")
    end
  end

  def timed_schedule(event)
    start = event.starts_at
    return start.strftime("%b %-d, %Y · %H:%M") if event.ends_at.blank?

    finish = event.ends_at
    duration = format_duration(event.duration)

    if finish.to_date == start.to_date
      "#{start.strftime('%b %-d, %Y · %H:%M')} – #{finish.strftime('%H:%M')} · #{duration}"
    else
      "#{start.strftime('%b %-d · %H:%M')} → #{finish.strftime('%b %-d · %H:%M')} · #{duration}"
    end
  end

  def all_day_schedule_lines(event)
    start = event.starts_at.to_date
    span = event.day_span

    if span && span > 1
      { main: "#{start.strftime('%b %-d')} – #{event.ends_at.to_date.strftime('%b %-d, %Y')}", sub: "All day · #{span} days" }
    else
      { main: start.strftime("%b %-d, %Y"), sub: "All day · #{start.strftime('%A')}" }
    end
  end

  def timed_schedule_lines(event)
    start = event.starts_at
    return { main: start.strftime("%b %-d, %Y · %H:%M"), sub: start.strftime("%A") } if event.ends_at.blank?

    finish = event.ends_at
    duration = format_duration(event.duration)

    if finish.to_date == start.to_date
      { main: "#{start.strftime('%b %-d, %Y · %H:%M')} – #{finish.strftime('%H:%M')}",
        sub: [ start.strftime("%A"), duration ].compact.join(" · ") }
    else
      { main: "#{start.strftime('%b %-d · %H:%M')} → #{finish.strftime('%b %-d · %H:%M')}", sub: duration }
    end
  end

  def format_duration(seconds)
    return nil if seconds.nil?

    hours, minutes = (seconds / 60).round.divmod(60)
    parts = []
    parts << "#{hours}h" if hours.positive?
    parts << "#{minutes}m" if minutes.positive?
    parts.join(" ").presence || "0m"
  end
end
