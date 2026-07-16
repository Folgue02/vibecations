# Join record placing a user in a vacation. It starts as a pending invitation
# (like a friend request) and becomes accepted when the invitee joins. The role
# controls what the member may do:
#   tourist – plain member: can view only
#   guide   – co-administrator: can manage events and invite tourists
# (The vacation's author always outranks both; see Vacation#role_of.)
class Membership < ApplicationRecord
  belongs_to :vacation
  belongs_to :user
  belongs_to :invited_by, class_name: "User", optional: true

  enum :role, { tourist: 0, guide: 1 }
  enum :status, { pending: 0, accepted: 1 }

  validates :user_id, uniqueness: { scope: :vacation_id }

  def role_label
    guide? ? "Guide" : "Tourist"
  end
end
