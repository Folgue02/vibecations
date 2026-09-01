# Join record placing a user in a vacation. It starts as a pending invitation
# (like a friend request) and becomes accepted when the invitee joins. The role
# controls what the member may do:
#   tourist – plain member: can view only
#   guide   – co-administrator: can manage events and invite tourists
# (The vacation's author always outranks both; see Vacation#role_of.)
class Membership < ApplicationRecord
  include BroadcastsTripRefresh
  belongs_to :vacation
  belongs_to :user
  belongs_to :invited_by, class_name: "User", optional: true

  enum :role, { tourist: 0, guide: 1 }
  enum :status, { pending: 0, accepted: 1 }

  validates :user_id, uniqueness: { scope: :vacation_id }

  # A pledge and a travel plan both belong to a participant: whoever leaves the
  # trip (or is removed, or declines the invitation) takes their promised money
  # and their arrival with them. Without this the funding card contradicts itself
  # — funds and the "pledged by N of M" count would keep counting someone who has
  # no row to show it against — and Arrivals & departures lists a boarding pass
  # for somebody who isn't on the trip.
  after_destroy :discard_pledge
  after_destroy :discard_travel_plan

  def role_label
    guide? ? "Guide" : "Tourist"
  end

  private

  def discard_pledge
    Pledge.where(vacation_id: vacation_id, user_id: user_id).destroy_all
  end

  def discard_travel_plan
    TravelPlan.where(vacation_id: vacation_id, user_id: user_id).destroy_all
  end
end
