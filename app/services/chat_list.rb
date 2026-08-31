# The Chats page: direct conversations, newest first.
#
# A row names a person and quotes what they last said. When that person is not a
# friend the row says so, with the trip that connects you — otherwise a name you
# don't recognise is a name you don't trust.
class ChatList
  Chat = Struct.new(:conversation, :other, :last_message, :unread, :shared_trip, keyword_init: true) do
    def unread? = unread.to_i.positive?
    def stranger? = shared_trip.present?
  end

  def self.for(user) = new(user).to_a

  def initialize(user)
    @user = user
  end

  def to_a
    conversations = @user.direct_conversations.to_a
    last = last_messages_for(conversations)
    unread = ConversationRead.unread_counts(@user, conversations.map(&:id))
    friend_ids = @user.friends.ids
    companions = @user.trip_companions

    chats = conversations.filter_map do |conversation|
      other = conversation.other_participant(@user)
      next if other.nil?

      Chat.new(conversation: conversation, other: other,
               last_message: last[conversation.id], unread: unread[conversation.id],
               shared_trip: (companions[other] unless friend_ids.include?(other.id)))
    end

    # Newest first: a conversation page is answered top-down.
    chats.sort_by { |chat| -(chat.last_message&.created_at || chat.conversation.created_at).to_i }
  end

  private

  def last_messages_for(conversations)
    latest_ids = Message.where(conversation_id: conversations.map(&:id))
                        .group(:conversation_id).maximum(:id).values
    Message.where(id: latest_ids)
           .includes(:user, message_references: :referenceable)
           .index_by(&:conversation_id)
  end
end
