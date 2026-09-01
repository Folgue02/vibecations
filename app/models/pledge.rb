# One member's pledge toward a trip: how much money they'll put into the shared
# pot. Funds (Vacation#funds) is the sum of all pledges. One per user per trip.
# A pledge is never compared to any single person's share — how the group
# actually splits costs is left to them.
class Pledge < ApplicationRecord
  include BroadcastsTripRefresh
  belongs_to :vacation
  belongs_to :user

  # A zero pledge is not a promise — it's the absence of one, which is what
  # removing the pledge says. Keeping it out of the table keeps "pledged by N"
  # honest.
  validates :amount, numericality: { greater_than: 0 }
  validates :user_id, uniqueness: { scope: :vacation_id }
end
