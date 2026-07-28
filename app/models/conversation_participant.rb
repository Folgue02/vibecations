# Membership in a direct conversation (the two people in a DM). Channels don't
# use this — their membership is derived from the vacation's participants.
class ConversationParticipant < ApplicationRecord
  belongs_to :conversation
  belongs_to :user

  validates :user_id, uniqueness: { scope: :conversation_id }
end
