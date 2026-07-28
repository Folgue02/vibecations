# A single chat message authored by a user in a conversation. On creation it is
# broadcast to everyone subscribed to the conversation's (signed) stream, so it
# appears live without a reload. The server is the source of truth — there is no
# optimistic client rendering.
class Message < ApplicationRecord
  # How many messages load at once (initial page and each "load earlier").
  PAGE_SIZE = 30

  belongs_to :conversation, touch: true # bump the conversation so DM inboxes sort by recent activity
  belongs_to :user

  has_many :message_references, dependent: :destroy
  has_many :notifications, dependent: :destroy

  validates :body, presence: true, length: { maximum: 5000 }

  before_create :extract_mentions
  after_create :record_mentions
  after_create_commit :broadcast_created

  private

  # Rewrite typed @names into canonical markers and stash who was mentioned.
  def extract_mentions
    return if conversation.nil?

    self.body, @mentioned_user_ids = MentionParser.new(conversation.participants).rewrite(body.to_s)
  end

  # Persist a reference per mention and notify each mentioned user (not yourself).
  def record_mentions
    Array(@mentioned_user_ids).uniq.each do |uid|
      message_references.create!(referenceable_type: "User", referenceable_id: uid)
      notifications.create!(recipient_id: uid, kind: :mention) unless uid == user_id
    end
  end

  def broadcast_created
    broadcast_append_to conversation,
                        target: "messages",
                        partial: "messages/message",
                        locals: { message: self }
  end
end
