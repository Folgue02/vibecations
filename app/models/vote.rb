# A single-choice vote a user casts on a preplan proposal (a DateProposal or a
# Vision). The unique index on (user, vacation, votable_type) enforces one vote
# per person per kind of proposal, per trip.
class Vote < ApplicationRecord
  include BroadcastsTripRefresh
  belongs_to :user
  belongs_to :vacation
  belongs_to :votable, polymorphic: true

  validates :user_id, uniqueness: { scope: [ :vacation_id, :votable_type ],
                                     message: "has already voted in this poll" }
end
