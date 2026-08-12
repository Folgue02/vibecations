module EventsHelper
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
  def event_schedule(event)
    return nil if event.starts_at.blank?

    event.all_day? ? all_day_schedule(event) : timed_schedule(event)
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

  # The left-gutter time label for an event row.
  def event_timeline_time(event)
    return nil if event.starts_at.blank?

    event.all_day? ? "all-day" : event.starts_at.strftime("%H:%M")
  end

  private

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

  def format_duration(seconds)
    return nil if seconds.nil?

    hours, minutes = (seconds / 60).round.divmod(60)
    parts = []
    parts << "#{hours}h" if hours.positive?
    parts << "#{minutes}m" if minutes.positive?
    parts.join(" ").presence || "0m"
  end
end
