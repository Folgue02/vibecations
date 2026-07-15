# Join record placing a user in a vacation as a member.
class Membership < ApplicationRecord
  belongs_to :vacation
  belongs_to :user

  validates :user_id, uniqueness: { scope: :vacation_id }
end
