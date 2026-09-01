# One person's pitch for what the trip should be — the group's candidate
# descriptions during the preplan stage. Everyone votes single-choice (see
# Votable); the author locks in the winner as the vacation's description.
class Vision < ApplicationRecord
  include BroadcastsTripRefresh
  include Votable

  belongs_to :vacation
  belongs_to :proposed_by, class_name: "User"

  validates :body, presence: true, length: { maximum: 2000 }
  validates :proposed_by_id, uniqueness: { scope: :vacation_id, message: "already added a vision for this trip" }
end
