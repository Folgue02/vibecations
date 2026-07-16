module EventsHelper
  # Human-readable schedule for an event, or nil when it has no start.
  # All-day events never show a time; timed events show start, end and duration.
  def event_schedule(event)
    return nil if event.starts_at.blank?

    event.all_day? ? all_day_schedule(event) : timed_schedule(event)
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
