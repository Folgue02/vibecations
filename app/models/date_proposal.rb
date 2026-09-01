# A candidate date range for a trip, proposed during the preplan stage. Any
# participant can propose one; everyone votes single-choice (see Votable), and
# the author locks in the winner to set the trip's dates.
class DateProposal < ApplicationRecord
  include BroadcastsTripRefresh
  include Votable

  belongs_to :vacation
  belongs_to :proposed_by, class_name: "User"

  validates :start_date, :end_date, presence: true
  validates :note, length: { maximum: 140 }, allow_blank: true
  validates :proposed_by_id, uniqueness: { scope: :vacation_id, message: "already proposed dates for this trip" }
  validate :end_on_or_after_start

  # Inclusive day count for the proposed range.
  def days
    return 0 if start_date.blank? || end_date.blank?

    (end_date - start_date).to_i + 1
  end

  # Weekend (Sat/Sun) days in the range, and the weekdays (the rest).
  def weekend_days
    return 0 if start_date.blank? || end_date.blank?

    (start_date..end_date).count { |d| d.saturday? || d.sunday? }
  end

  def weekdays
    days - weekend_days
  end

  private

  def end_on_or_after_start
    return if start_date.blank? || end_date.blank?

    errors.add(:end_date, "must be on or after the start date") if end_date < start_date
  end
end
