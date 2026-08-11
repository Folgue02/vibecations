# Posts a muted, log-style line into a vacation's general channel — e.g.
# "Alice added the stay “Seaside Villa”". The +text+ is the action phrase; the
# actor's name is prepended when rendered (see messages/_message).
#
# These lines reuse the chat machinery (they broadcast live like any message) but
# are deliberately quiet: no @mention parsing, no notifications, and excluded
# from unread counts (see Message#extract_mentions and ConversationRead).
#
# Logging must never break the action it describes, so failures are swallowed.
class SystemMessage
  def self.post(vacation, actor, text)
    return if vacation.nil? || actor.nil? || text.blank?

    vacation.general_conversation.messages.create!(user: actor, body: text, system: true)
  rescue StandardError => e
    Rails.logger.warn("SystemMessage.post failed: #{e.class}: #{e.message}")
    nil
  end
end
