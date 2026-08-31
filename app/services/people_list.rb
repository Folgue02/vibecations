# Everyone you can talk to, in one list.
#
# Wider than "your friends": a trip companion you never added can still message
# you, and that conversation belongs on the People page too.
#
# A person carries whatever is known about them — a last message and an unread
# count if you have been talking, nothing if you haven't — so the page can be one
# list rather than a "conversations" group and a "friends" group with everyone
# you'd messaged appearing in both.
class PeopleList
  Person = Struct.new(:user, :conversation, :last_message, :unread, keyword_init: true) do
    def talking? = last_message.present?
    def unread? = unread.to_i.positive?
  end

  def self.for(user) = new(user).to_a

  def initialize(user)
    @user = user
  end

  def to_a
    conversations = @user.direct_conversations.to_a
    last = last_messages_for(conversations)
    unread = ConversationRead.unread_counts(@user, conversations.map(&:id))

    by_user = {}
    conversations.each do |conversation|
      other = conversation.other_participant(@user)
      next if other.nil?

      by_user[other.id] = Person.new(user: other, conversation: conversation,
                                     last_message: last[conversation.id],
                                     unread: unread[conversation.id])
    end
    @user.friends.includes(avatar_attachment: :blob).each do |friend|
      by_user[friend.id] ||= Person.new(user: friend)
    end

    sort(by_user.values)
  end

  private

  # Anyone you have been talking to, most recent first; then everyone else by
  # name. One ordering rule, so a row never moves for a reason you can't see.
  def sort(people)
    talking, quiet = people.partition(&:talking?)
    talking.sort_by! { |person| -person.last_message.created_at.to_i }
    quiet.sort_by! { |person| person.user.display_name.to_s.downcase }
    talking + quiet
  end

  # Two queries: newest id per conversation, then those messages.
  def last_messages_for(conversations)
    latest_ids = Message.where(conversation_id: conversations.map(&:id))
                        .group(:conversation_id).maximum(:id).values
    Message.where(id: latest_ids)
           .includes(:user, message_references: :referenceable)
           .index_by(&:conversation_id)
  end
end
