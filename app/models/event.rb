# An item planned for a vacation. Its +kind+ (activity/place) is just a label;
# either kind can name a +location+. Scheduling is flexible: a start can be a
# plain date (all-day) or a datetime, and the extent is given as either an end
# or a duration (the other is derived). See #duration / #day_span and the
# event_schedule helper for how this is presented.
class Event < ApplicationRecord
  include Reactable

  belongs_to :vacation
  # Who proposed this, when it came in as a tourist's suggestion (nil for content
  # a manager added directly).
  belongs_to :suggested_by, class_name: "User", optional: true

  # Reaction catalog for events (see Reactable). Positive first, then negative.
  REACTIONS = {
    "fun"          => { label: "Fun",          emoji: "🎉", polarity: :positive },
    "relaxing"     => { label: "Relaxing",     emoji: "😌", polarity: :positive },
    "entertaining" => { label: "Entertaining", emoji: "🤩", polarity: :positive },
    "worth_it"     => { label: "Worth it",     emoji: "👍", polarity: :positive },
    "beautiful"    => { label: "Beautiful",    emoji: "😍", polarity: :positive },
    "boring"       => { label: "Boring",       emoji: "😴", polarity: :negative },
    "tiring"       => { label: "Tiring",       emoji: "🥵", polarity: :negative },
    "repetitive"   => { label: "Repetitive",   emoji: "🔁", polarity: :negative },
    "overrated"    => { label: "Overrated",    emoji: "👎", polarity: :negative },
    "pricey"       => { label: "Pricey",       emoji: "💸", polarity: :negative }
  }.freeze

  enum :kind, { activity: 0, place: 1 }
  # confirmed = part of the plan; suggested = a tourist's proposal awaiting a
  # guide's approval. Suggested items are excluded from budget totals.
  enum :status, { confirmed: 0, suggested: 1 }

  # Who may edit/remove this event: any manager (author/guide), or — while it's
  # still just a suggestion and the trip is editable — the tourist who proposed it.
  def editable_by?(user)
    return false if user.nil? || vacation.nil?

    vacation.manages_events?(user) ||
      (suggested? && suggested_by_id == user.id && vacation.editable?)
  end

  # Whether +user+ may add/remove reactions right now. Any participant can react
  # while planning; on course, only events that haven't happened yet (unscheduled
  # events count as not-yet-happened); never once finished. (Query helpers like
  # reaction_users/user_reaction come from the Reactable concern.)
  def reactable?(user, now = Time.current)
    return false if user.nil? || vacation.nil?
    return false if vacation.finished?
    return false unless vacation.participant?(user)
    return true if vacation.planning?

    starts_at.blank? || starts_at > now
  end

  # Virtual inputs from the event form. The stored schedule (starts_at, ends_at,
  # all_day) is composed from these before validation; when they're blank — e.g.
  # records built directly in tests or seeds — the stored values are left as-is.
  attr_accessor :start_on, :start_at_local, :end_on, :end_at_local, :end_mode, :duration_amount

  before_validation :compose_schedule

  validates :name, presence: true
  validates :emoji, length: { maximum: 16 }, allow_blank: true
  validates :expected_price, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validate :ends_after_starts
  validate :within_vacation_dates
  validate :starts_in_future_when_on_course

  # True when the event's date range overlaps the inclusive [from, to] window.
  # Unscheduled events (no start) are never in a window. Covers timed and
  # all-day events, single- or multi-day, and events already in progress.
  def occurs_between?(from_date, to_date)
    return false if starts_at.blank?

    first = starts_at.to_date
    last = (ends_at || starts_at).to_date
    first <= to_date && last >= from_date
  end

  # Length of a timed event as seconds, or nil when all-day / open-ended.
  def duration
    return nil if all_day? || starts_at.blank? || ends_at.blank?

    ends_at - starts_at
  end

  # Whole days an all-day event spans, inclusive (1 for a single day), or nil.
  def day_span
    return nil unless all_day? && starts_at.present?

    finish = ends_at&.to_date || starts_at.to_date
    (finish - starts_at.to_date).to_i + 1
  end

  # Decomposes the stored schedule back into the virtual form fields so the edit
  # form is pre-filled. An existing end is shown as an explicit end (not a
  # duration).
  def populate_schedule_form
    return if starts_at.blank?

    if all_day?
      self.start_on = starts_at.to_date.iso8601
      if ends_at.present?
        self.end_mode = "end"
        self.end_on = ends_at.to_date.iso8601
      end
    else
      self.start_at_local = starts_at.strftime("%Y-%m-%dT%H:%M")
      if ends_at.present?
        self.end_mode = "end"
        self.end_at_local = ends_at.strftime("%Y-%m-%dT%H:%M")
      end
    end
  end

  private

  def compose_schedule
    compose_start
    compose_end
  end

  def compose_start
    if all_day && start_on.present?
      self.starts_at = Date.parse(start_on)
    elsif !all_day && start_at_local.present?
      self.starts_at = Time.zone.parse(start_at_local)
    end
  rescue ArgumentError
    errors.add(:base, "The start date is invalid.")
  end

  def compose_end
    return if end_mode.blank?

    self.ends_at =
      case end_mode
      when "duration" then end_from_duration
      when "end" then composed_end_value
      end
  rescue ArgumentError
    errors.add(:base, "The end date is invalid.")
  end

  def end_from_duration
    return nil if starts_at.blank? || duration_amount.blank?

    amount = duration_amount.to_f
    if all_day
      days = [ amount.to_i, 1 ].max
      starts_at.to_date + (days - 1)
    else
      starts_at + amount.hours
    end
  end

  def composed_end_value
    if all_day
      end_on.present? ? Date.parse(end_on) : nil
    else
      end_at_local.present? ? Time.zone.parse(end_at_local) : nil
    end
  end

  def ends_after_starts
    return if ends_at.blank?

    if starts_at.blank?
      errors.add(:base, "Add a start before an end.")
    elsif ends_at < starts_at
      errors.add(:base, "The end must be after the start.")
    end
  end

  # An event's dates must fall within its vacation's range (inclusive). The
  # vacation always has a start_date; its end_date is optional (open-ended).
  def within_vacation_dates
    return if starts_at.blank? || vacation.nil? || vacation.start_date.blank?

    first = starts_at.to_date
    last = (ends_at || starts_at).to_date

    if first < vacation.start_date
      errors.add(:base, "The event can't start before the vacation begins (#{vacation.start_date.strftime('%b %-d, %Y')}).")
    end

    if vacation.end_date && last > vacation.end_date
      errors.add(:base, "The event can't run past the vacation's end (#{vacation.end_date.strftime('%b %-d, %Y')}).")
    end
  end

  # Once the trip is on course, a *newly created* event can only be scheduled for
  # the future (all-day events for today or later). Existing events can be edited
  # freely — you might be fixing up what already happened mid-trip. Unscheduled
  # events are exempt, and planning/finished trips aren't affected here.
  def starts_in_future_when_on_course
    return unless vacation&.on_course?
    return unless new_record?
    return if starts_at.blank?

    too_early = all_day? ? starts_at.to_date < Date.current : starts_at <= Time.current
    errors.add(:base, "While the trip is on course, events can only be scheduled for the future.") if too_early
  end
end
