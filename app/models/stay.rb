# A place the group stays at for part of the vacation (check-in start_date,
# check-out end_date, dates only). Priced either per night or as a full total.
class Stay < ApplicationRecord
  belongs_to :vacation
  # Who proposed this, when it came in as a tourist's suggestion (nil otherwise).
  belongs_to :suggested_by, class_name: "User", optional: true

  has_many_attached :photos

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

  # What this stay costs in total: the price as-is, or price × nights.
  def total_cost
    return 0 if price.blank?

    per_day? ? price * nights : price
  end

  def main_photo
    photos.first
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
