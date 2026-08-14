# A member's arrival and/or departure for a trip — when (and optionally where) a
# person shows up and heads home. Both legs are optional; each leg needs a day,
# its time and place are optional. One per user per trip; only the owner edits it.
class TravelPlan < ApplicationRecord
  belongs_to :vacation
  belongs_to :user

  validates :user_id, uniqueness: { scope: :vacation_id }

  def arrival? = arrival_on.present?
  def departure? = departure_on.present?
  def any_leg? = arrival? || departure?

  def arrival_located? = arrival_latitude.present? && arrival_longitude.present?
  def departure_located? = departure_latitude.present? && departure_longitude.present?
end
