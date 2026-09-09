# The unread counts on a trip page: the Chat nav row's total, and one per
# conversation in the Chat tab.
#
# These are the one part of a trip that changes on every message, and they are
# the reason a message used to refresh the whole page for everyone watching — a
# 90ms render to move a small number. Instead each reader is sent just their
# badges, which is a query and a few lines of HTML.
#
# Per *reader*, because unread is not a property of the trip: your count is not
# mine, and it is zero for whoever sent the message. That is also why this can't
# be one broadcast to a shared stream.
class ChatBadges
  def self.for(vacation)
    new(vacation)
  end

  def initialize(vacation)
    @vacation = vacation
  end

  # Send every participant their own badges.
  def broadcast_all
    readers.each { |reader| broadcast_to(reader) }
  end

  # Send one reader theirs — used when they mark a conversation read, so the
  # count for the thread they are actually looking at doesn't linger.
  def broadcast_to(reader)
    Turbo::StreamsChannel.broadcast_render_to(
      [ reader, @vacation ],
      partial: "conversations/unread_streams",
      locals: { conversations: conversations, counts: counts_for(reader) }
    )
  end

  # The same streams as a string, for a controller to hand straight back to the
  # request that triggered them (no round trip through the cable).
  def streams_for(reader)
    ApplicationController.render(
      partial: "conversations/unread_streams", formats: [ :turbo_stream ],
      locals: { conversations: conversations, counts: counts_for(reader) }
    )
  end

  private

  def readers
    @readers ||= @vacation.participant_list
  end

  def conversations
    @conversations ||= [ @vacation.general_conversation, *@vacation.threads ].compact
  end

  def counts_for(reader)
    ConversationRead.unread_counts(reader, conversations.map(&:id))
  end
end
