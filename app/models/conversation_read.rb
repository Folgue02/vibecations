# Tracks how far a user has read in a conversation (the id of the newest message
# they've seen). Works for every conversation kind — channels derive their
# membership from the vacation, so they have no participant row to hang this on.
class ConversationRead < ApplicationRecord
  belongs_to :user
  belongs_to :conversation

  # Advance +user+'s read pointer in +conversation+ to +up_to_message_id+
  # (typically the latest message shown). No-op if they're already caught up.
  def self.mark_read(user, conversation, up_to_message_id)
    return if up_to_message_id.nil?

    record = find_or_initialize_by(user_id: user.id, conversation_id: conversation.id)
    return if record.last_read_message_id.to_i >= up_to_message_id

    record.last_read_message_id = up_to_message_id
    record.save!
  end

  # { conversation_id => unread_count } for the given conversations, counting only
  # messages from other people that are newer than the user's read pointer.
  # Conversations with nothing unread are omitted (treat as 0).
  def self.unread_counts(user, conversation_ids)
    ids = conversation_ids.to_a
    return {} if ids.empty?

    Message.where(conversation_id: ids)
           .where.not(user_id: user.id)
           .where(system: false) # log lines never mark a channel unread
           .joins("LEFT JOIN conversation_reads cr " \
                  "ON cr.conversation_id = messages.conversation_id AND cr.user_id = #{user.id.to_i}")
           .where("messages.id > COALESCE(cr.last_read_message_id, 0)")
           .group(:conversation_id)
           .count
  end
end
