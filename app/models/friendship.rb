# A directed friend request from +user+ (requester) to +friend+ (receiver).
# Acceptance is stored in the +status+ enum rather than a reciprocal row: the
# pair (requester, receiver) is unique, and helper methods on User expose the
# accepted set from either side.
class Friendship < ApplicationRecord
  belongs_to :user
  belongs_to :friend, class_name: "User"

  enum :status, { pending: 0, accepted: 1, rejected: 2 }

  validates :user_id, uniqueness: { scope: :friend_id }
  validate :not_self_referential

  private

  def not_self_referential
    errors.add(:friend, "can't be yourself") if user_id.present? && user_id == friend_id
  end
end
