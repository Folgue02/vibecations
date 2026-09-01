# A place the group stays at for part of the vacation (check-in start_date,
# check-out end_date, dates only). Priced either per night or as a full total.
class Stay < ApplicationRecord
  include BroadcastsTripRefresh
  include Reactable
  include Locatable

  belongs_to :vacation
  # Who first created this stay (set on create; blank for legacy content).
  belongs_to :created_by, class_name: "User", optional: true
  # Who proposed this, when it came in as a tourist's suggestion (nil otherwise).
  belongs_to :suggested_by, class_name: "User", optional: true

  include ImageValidatable
  # A wide banner-shaped cover, plus any number of extra free-aspect-ratio photos.
  has_one_attached :cover_photo
  has_many_attached :photos
  validates_image :cover_photo, :photos

  # Reaction catalog for stays (see Reactable) — tailored to accommodation, not
  # activities. Positive first, then negative.
  REACTIONS = {
    "cozy"     => { label: "Cozy",     emoji: "🛋️", polarity: :positive },
    "clean"    => { label: "Clean",    emoji: "✨", polarity: :positive },
    "pretty"   => { label: "Pretty",   emoji: "😍", polarity: :positive },
    "spacious" => { label: "Spacious", emoji: "🛏️", polarity: :positive },
    "central"  => { label: "Central",  emoji: "📍", polarity: :positive },
    "dirty"    => { label: "Dirty",    emoji: "🤢", polarity: :negative },
    "cramped"  => { label: "Cramped",  emoji: "📦", polarity: :negative },
    "ugly"     => { label: "Ugly",     emoji: "🙈", polarity: :negative },
    "noisy"    => { label: "Noisy",    emoji: "🔊", polarity: :negative },
    "unsafe"   => { label: "Unsafe",   emoji: "⚠️", polarity: :negative }
  }.freeze

  # confirmed = booked into the plan; suggested = a tourist's proposal awaiting a
  # guide's approval. Suggested stays are excluded from budget totals and don't
  # count as covering nights.
  enum :status, { confirmed: 0, suggested: 1 }

  validates :name, presence: true
  validates :start_date, :end_date, presence: true
  validates :price, numericality: { greater_than_or_equal_to: 0 }, allow_nil: true
  validate :end_on_or_after_start
  validate :within_vacation_dates

  # Nights between check-in and check-out (at least 1 for a same-day stay).
  def nights
    return 0 if start_date.blank? || end_date.blank?

    [ (end_date - start_date).to_i, 1 ].max
  end

  # Who may edit/remove this stay: any manager (author/guide), or — while it's
  # still just a suggestion and the trip is editable — the tourist who proposed it.
  def editable_by?(user)
    return false if user.nil? || vacation.nil?

    vacation.manages_events?(user) ||
      (suggested? && suggested_by_id == user.id && vacation.editable?)
  end

  # Whether +user+ may add/remove reactions right now. Mirrors events: any
  # participant can react while planning; on course, only stays not yet checked
  # into (start date still in the future); never once finished. (Query helpers
  # come from the Reactable concern.)
  def reactable?(user, today = Date.current)
    return false if user.nil? || vacation.nil?
    return false unless vacation.reactions_enabled?
    return false if vacation.finished?
    return false unless vacation.participant?(user)
    return true if vacation.planning?

    start_date.blank? || start_date > today
  end

  # What this stay costs in total: the price as-is, or price × nights.
  def total_cost
    return 0 if price.blank?

    per_day? ? price * nights : price
  end

  # The image that heads the stay: its cover if set, else the first extra photo.
  def main_photo
    cover_photo.attached? ? cover_photo : photos.first
  end

  # The extra (non-banner) photos: all of them when a cover is set, otherwise all
  # but the first — which main_photo is already showing as the banner.
  def extra_photos
    cover_photo.attached? ? photos.to_a : photos.to_a.drop(1)
  end

  # True when the stay's dates fall outside its vacation's range. Creation is
  # validated against the range, so this only becomes true after the trip's dates
  # are narrowed — a warning nudges to fix it (see VacationWarnings).
  def outside_vacation_dates?
    return false if start_date.blank? || vacation.nil? || vacation.start_date.blank?

    start_date < vacation.start_date || (vacation.end_date.present? && end_date.present? && end_date > vacation.end_date)
  end

  private

  def end_on_or_after_start
    return if start_date.blank? || end_date.blank?

    errors.add(:end_date, "must be on or after the start date") if end_date < start_date
  end

  def within_vacation_dates
    return if start_date.blank? || vacation.nil? || vacation.start_date.blank?

    if start_date < vacation.start_date
      errors.add(:base, "The stay can't start before the vacation begins (#{vacation.start_date.strftime('%b %-d, %Y')}).")
    end
    if vacation.end_date && end_date && end_date > vacation.end_date
      errors.add(:base, "The stay can't end after the vacation's end (#{vacation.end_date.strftime('%b %-d, %Y')}).")
    end
  end
end
