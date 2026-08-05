module EventsHelper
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

  # A stack of up to +limit+ reactor avatars, with a "+N" tile for the rest.
  def reactor_avatars(users, limit: 4)
    shown = users.first(limit)
    overflow = users.size - shown.size
    tiles = shown.map { |u| user_avatar(u, classes: "h-6 w-6 text-[10px] ring-1 ring-[color:var(--bg-base)]") }
    if overflow.positive?
      tiles << content_tag(:span, "+#{overflow}",
        class: "h-6 w-6 rounded-lg grid place-items-center text-[10px] font-semibold theme-icon-tile ring-1 ring-[color:var(--bg-base)]")
    end
    safe_join(tiles)
  end

  # Reactions grouped by their specific type for the detail-page breakdown, only
  # for types that actually have votes, in catalog order (positives first). Each
  # entry is [key, meta, [reactors]]. Works off the loaded association, so
  # preload event_reactions: :user to avoid N+1.
  def reaction_breakdown(event)
    by_key = event.event_reactions.group_by(&:reaction)
    EventReaction::REACTIONS.filter_map do |key, meta|
      reactors = by_key[key]&.map(&:user)
      [ key, meta, reactors ] if reactors.present?
    end
  end

  # A single toggle button for one reaction on an event, highlighted when the
  # current user has already picked it.
  def reaction_chip_button(event, key)
    meta = EventReaction.meta(key)
    active = event.reacted?(current_user, key)
    klass = "reaction-chip"
    klass += " reaction-chip-on-#{meta[:polarity] == :positive ? 'pos' : 'neg'}" if active

    button_to react_event_path(event), params: { reaction: key }, title: meta[:label],
              class: klass, aria: { pressed: active, label: meta[:label] } do
      safe_join([ meta[:emoji], " ", meta[:label] ])
    end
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
