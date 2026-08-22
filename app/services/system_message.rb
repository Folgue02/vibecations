# Posts a muted, log-style line into a vacation's general channel — e.g.
# "Alice added the stay $Seaside Villa". The +text+ is the action phrase; the
# actor's name is prepended when rendered (see messages/_message).
#
#   SystemMessage.post(vacation, user, "added the stay", subject: stay)
#
# An optional +subject+ (an Event or a Stay) is appended as a canonical mention
# marker, so the line links to the thing it describes exactly like a typed $stay
# mention does. Pass it only when the subject survives the action being logged —
# a removal must keep its plain quoted name, or it renders a broken chip on a
# line whose whole point is that the thing is gone.
#
# These lines reuse the chat machinery (they broadcast live like any message) but
# are deliberately quiet: no @mention parsing, no notifications, and excluded
# from unread counts (see Message#extract_mentions and ConversationRead). A
# subject is never a User: a User reference would notify them of a "mention".
#
# Logging must never break the action it describes, so failures are swallowed.
class SystemMessage
  LINKABLE = [ "Event", "Stay" ].freeze

  def self.post(vacation, actor, text, subject: nil)
    return if vacation.nil? || actor.nil? || text.blank?

    subject = nil unless linkable?(subject)
    body = subject ? "#{text} #{MentionParser.marker_for(subject)}" : text
    message = vacation.general_conversation.messages.new(user: actor, body:, system: true)
    message.system_subject = subject
    message.save!
    message
  rescue StandardError => e
    Rails.logger.warn("SystemMessage.post failed: #{e.class}: #{e.message}")
    nil
  end

  # A subject only links when it's a persisted Event or Stay. Anything else is
  # dropped rather than raised on: the line still has to be posted.
  def self.linkable?(subject)
    return false if subject.nil?
    return true if LINKABLE.include?(subject.class.name) && subject.persisted?

    Rails.logger.warn("SystemMessage: ignoring unlinkable subject #{subject.class.name}")
    false
  end
  private_class_method :linkable?
end
