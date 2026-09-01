# An item planned for a vacation. Its +kind+ (activity/place) is just a label;
# either kind can name a +location+. Scheduling is flexible: a start can be a
# plain date (all-day) or a datetime, and the extent is given as either an end
# or a duration (the other is derived). See #duration / #day_span and the
# event_schedule helper for how this is presented.
class Event < ApplicationRecord
  include BroadcastsTripRefresh
  include Reactable
  include Locatable

  belongs_to :vacation
  # Who first created this item (set on create; blank for legacy content that
  # predates the field and was never a suggestion).
  belongs_to :created_by, class_name: "User", optional: true
  # Who proposed this, when it came in as a tourist's suggestion (nil for content
  # a manager added directly).
  belongs_to :suggested_by, class_name: "User", optional: true

  # A place (kind: place) is a container: a date-ranged segment of the trip that
  # holds activities. Nesting is one level deep and always optional — an activity
  # may live inside a place or stand on its own (parent_id nil, shown in the "Not
  # in a place" timeline). Only a place may be a parent. Deleting a place cascades
  # to its activities.
  belongs_to :parent, class_name: "Event", optional: true, inverse_of: :children
  has_many :children, class_name: "Event", foreign_key: :parent_id,
                      inverse_of: :parent, dependent: :destroy

  # Itemised, typed costs for this event. Edited inline on the event form; a blank
  # amount row is dropped rather than saved.
  has_many :cost_lines, as: :costable, dependent: :destroy, inverse_of: :costable
  accepts_nested_attributes_for :cost_lines, allow_destroy: true,
                                             reject_if: ->(attrs) { attrs[:amount].blank? }

  scope :top_level, -> { where(parent_id: nil) }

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
    return false unless vacation.reactions_enabled?
    return false if vacation.finished?
    return false unless vacation.participant?(user)
    return true if vacation.planning?

    starts_at.blank? || starts_at > now
  end

  # A place is a container (holds activities); everything else is a leaf.
  def container? = place?

  # Sum of this event's itemised cost lines.
  def cost_lines_total
    cost_lines.sum { |line| line.amount || 0 }
  end

  # The emoji to show for this event. Falls back to a kind-appropriate default
  # when none was set: a flag for a place, a location pin for an activity.
  def display_emoji
    emoji.presence || (place? ? "🚩" : "📍")
  end

  # Whether this child *begins* inside its parent place. Only the start is
  # measured: an activity that runs past the end of its place — a dinner that
  # outlasts the afternoon in town — is ordinary, and flagging it would be noise.
  # Top-level events and unscheduled ones are treated as aligned. A child is
  # *hard-validated* against this on save (see within_parent_place_dates), but a
  # place's own dates can still be narrowed later — the resulting misalignment is
  # surfaced as a warning rather than blocked (see VacationWarnings).
  def within_parent_dates?
    return true if parent.nil? || starts_at.blank? || parent.starts_at.blank?
    return within_parent_days? unless timed_parent_window?

    starts_at.between?(parent.starts_at, parent.ends_at)
  end

  # "hours" when the place is measured on the clock, "dates" when it is a plain
  # day range — the badge, the sheet banner and the validation all name the same
  # bound, which is the one the reader can see on the place itself.
  def parent_window_unit
    timed_parent_window? ? "hours" : "dates"
  end

  # A child is measured on the clock only when both it and its place have one: an
  # all-day activity starts at midnight, which no timed place would contain.
  def timed_parent_window?
    parent.present? && !all_day? && !parent.all_day? && parent.ends_at.present?
  end

  # Day granularity: what a place without times is measured in, and the only
  # comparison that makes sense for a child that has no time of its own — an
  # all-day activity starts at midnight, which no timed place would contain.
  def within_parent_days?
    parent_first = parent.starts_at.to_date
    parent_last = (parent.ends_at || parent.starts_at).to_date
    starts_at.to_date.between?(parent_first, parent_last)
  end

  def misaligned_with_parent?
    parent_id.present? && !within_parent_dates?
  end

  # True when the event's dates fall outside its vacation's range. Creation is
  # validated against the range, so this only becomes true after the trip's dates
  # are narrowed — a warning nudges to fix it (see VacationWarnings).
  def outside_vacation_dates?
    return false if starts_at.blank? || vacation.nil? || vacation.start_date.blank?

    first = starts_at.to_date
    last = (ends_at || starts_at).to_date
    first < vacation.start_date || (vacation.end_date.present? && last > vacation.end_date)
  end

  # Virtual inputs from the event form. The stored schedule (starts_at, ends_at,
  # all_day) is composed from these before validation; when they're blank — e.g.
  # records built directly in tests or seeds — the stored values are left as-is.
  # `start_on` + `start_time` are what the activity form posts, and the *time* is
  # what decides `all_day` — a separate switch could contradict the fields, which
  # is how the date pickers once ended up refusing every date (see UI_PATTERNS).
  # `start_at_local` stays as an equivalent one-field input for seeds, tests and
  # any caller that already has a datetime.
  # `end_time` is the activity form's whole end control: a time, or blank for no
  # end. It is authoritative whenever it was *posted* — blank means "clear the
  # end", which a nil (not posted at all) must not do, or every caller that never
  # mentions an end would silently wipe one.
  attr_accessor :start_on, :start_time, :start_at_local, :end_time,
                :end_on, :end_at_local, :end_mode, :duration_amount

  before_validation :compose_schedule

  validates :name, presence: true
  # Any emoji at all is welcome — the field is free text so the OS keyboard can
  # offer the lot — but only an emoji. Without this a typed word lands wherever an
  # icon belongs: the timeline, the map pin, the coverage strip.
  #
  # 16 characters, not 16 emoji: one glyph can be several codepoints (the family
  # 👨‍👩‍👧‍👦 is seven, and so is a Scotland flag).
  EMOJI_ONLY = /\A(?:\p{Extended_Pictographic}|\p{Emoji_Component}|\u{200D}|\u{FE0F})+\z/
  validates :emoji, length: { maximum: 16 },
                    format: { with: EMOJI_ONLY, message: "has to be an emoji" },
                    allow_blank: true
  validate :ends_after_starts
  validate :within_vacation_dates
  validate :within_parent_place_dates
  validate :starts_in_future_when_on_course
  validate :nesting_rules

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

    self.start_on = starts_at.to_date.iso8601
    self.start_at_local = starts_at.strftime("%Y-%m-%dT%H:%M") unless all_day?
    self.start_time = starts_at.strftime("%H:%M") unless all_day?

    return if ends_at.blank?

    self.end_mode = "end"
    # `end_on` is filled whatever the shape: the place form asks for a To *date*
    # beside its optional time, so a timed place that ends on a later day loses
    # its end date if only the time comes back.
    self.end_on = ends_at.to_date.iso8601
    return if all_day?

    self.end_at_local = ends_at.strftime("%Y-%m-%dT%H:%M")
    self.end_time = ends_at.strftime("%H:%M")
  end

  private

  def compose_schedule
    compose_start
    compose_end
  end

  # A day, and a time only if it has one. `all_day` is *derived*, never posted:
  # a time means a moment, no time means the whole day.
  def compose_start
    if start_on.present?
      self.all_day = start_time.blank?
      self.starts_at =
        if start_time.present?
          Time.zone.parse("#{start_on} #{start_time}")
        else
          Date.parse(start_on)
        end
    elsif start_at_local.present?
      self.all_day = false
      self.starts_at = Time.zone.parse(start_at_local)
    end
  rescue ArgumentError
    errors.add(:base, "The start date is invalid.")
  end

  def compose_end
    # The form's own fields win whenever either is in play. `end_time` counts as
    # in play even when blank — that is how "clear the end" is said — while
    # `end_on` alone is how a place says it, and how seeds and tests do.
    return compose_end_from_time if !end_time.nil? || end_on.present?
    return if end_mode.blank?

    self.ends_at =
      case end_mode
      when "duration" then end_from_duration
      when "end" then composed_end_value
      end
  rescue ArgumentError
    errors.add(:base, "The end date is invalid.")
  end

  # The end, from the form's own fields.
  #
  # Two shapes share this path, told apart by whether an end *date* was given:
  #
  #   * an **activity** gives only a time, on the start's day — and rolls over
  #     when it is not after the start, because 22:00 → 01:00 is the ordinary
  #     night out and "the next day" is the only reading that isn't an error;
  #   * a **place** gives a date, optionally with a time. It spans days by
  #     nature, so nothing rolls over: the date said what it meant.
  #
  # The cost of the activity rule, deliberately taken: an activity cannot run
  # past the *second* midnight. Something that long without a break is a place.
  def compose_end_from_time
    self.ends_at = composed_end_from_form
  rescue ArgumentError
    errors.add(:base, "The end time is invalid.")
  end

  def composed_end_from_form
    return nil if starts_at.blank?
    return nil if end_time.blank? && end_on.blank?

    place? ? composed_place_end : composed_activity_end
  end

  # A place spans days by nature, so nothing about it rolls over: "starts 18:00,
  # ends 09:00" is a mistake to report, not the next morning. Leaving the roll-over
  # in let a backwards place through — it silently became a day longer instead of
  # failing validation.
  def composed_place_end
    finish = end_on.present? ? Date.parse(end_on) : starts_at.to_date
    # An end time says nothing without a start time: the place is a date range.
    return finish if all_day?
    return Time.zone.parse("#{finish} #{end_time}") if end_time.present?

    # Timed start, day-granular end: it covers that last day, so it ends with it.
    # Midnight would put the end *before* the start on a single-day place.
    Time.zone.parse("#{finish} 23:59")
  end

  def composed_activity_end
    return nil if all_day? # an all-day thing has no time to end at

    finish = Time.zone.parse("#{starts_at.to_date} #{end_time}")
    finish <= starts_at ? finish + 1.day : finish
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

  # An activity grouped under a place must fall within that place's date range.
  # (Aligned/unscheduled/top-level events pass — see within_parent_dates?.)
  def within_parent_place_dates
    return if within_parent_dates?

    errors.add(:base, "This activity must fall within its place's #{parent_window_phrase}.")
  end

  # The window in the terms the place is measured in — hours when it has them,
  # days otherwise — so the message names the bound the reader can actually see
  # on the place.
  def parent_window_phrase
    if timed_parent_window?
      same_day = parent.starts_at.to_date == parent.ends_at.to_date
      first = parent.starts_at.strftime(same_day ? "%H:%M" : "%b %-d, %H:%M")
      last = parent.ends_at.strftime(same_day ? "%H:%M" : "%b %-d, %H:%M")
      return "hours (#{first} – #{last})"
    end

    first_on = parent.starts_at.to_date.strftime("%b %-d")
    last_on = (parent.ends_at || parent.starts_at).to_date.strftime("%b %-d, %Y")
    "dates (#{first_on} – #{last_on})"
  end

  # One-level nesting. Nesting is optional (a top-level activity is fine); these
  # rules only constrain what a *nested* event may look like: a place can't be put
  # inside another place, an activity can only be grouped under a place (not under
  # another activity), and a child must share its parent's vacation.
  def nesting_rules
    return if parent_id.blank?

    errors.add(:base, "A place can't be placed inside another place.") if place?
    errors.add(:base, "An activity can only be grouped under a place, not under another activity.") if parent && !parent.place?
    errors.add(:base, "The place must belong to the same trip.") if parent && parent.vacation_id != vacation_id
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
