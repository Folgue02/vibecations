# Shared voting behaviour for preplan proposals (DateProposal, Vision). Voting is
# single-choice: each user has at most one vote per kind of proposal per trip.
module Votable
  extend ActiveSupport::Concern

  included do
    has_many :votes, as: :votable, dependent: :destroy
  end

  def vote_count
    votes.size
  end

  def voted_by?(user)
    user.present? && votes.any? { |v| v.user_id == user.id }
  end

  # Toggle this user's single choice: clicking their current pick removes it;
  # otherwise their one vote (for this kind, in this trip) moves here.
  def toggle_vote(user)
    if (mine = votes.find_by(user_id: user.id))
      mine.destroy
    else
      Vote.where(user_id: user.id, vacation_id: vacation_id, votable_type: self.class.name).destroy_all
      votes.create!(user_id: user.id, vacation_id: vacation_id)
    end
  end
end
