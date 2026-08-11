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

  # Rewrite typed mentions into canonical markers and stash the resolved refs.
  # System (log) lines are stored verbatim — no mention parsing or notifications.
  def extract_mentions
    return if conversation.nil? || system?

    self.body, @references = MentionParser.new(mention_entries).rewrite(body.to_s)
  end

  # Everything mentionable in this conversation: its people (@), plus — in a
  # vacation channel — the trip's events (#) and stays ($). DMs have no vacation,
  # so they only resolve @user mentions.
  def mention_entries
    entries = conversation.participants.map do |u|
      { sigil: "@", type: "User", id: u.id, label: u.display_name, code: u.friend_code }
    end
    if (vacation = conversation.vacation)
      vacation.events.each { |e| entries << { sigil: "#", type: "Event", id: e.id, label: e.name } }
      vacation.stays.each { |s| entries << { sigil: "$", type: "Stay", id: s.id, label: s.name } }
    end
    entries
  end

  # Persist a reference per mention; notify each mentioned user (but not yourself).
  def record_mentions
    Array(@references).each do |ref|
      message_references.create!(referenceable_type: ref[:type], referenceable_id: ref[:id])
      next unless ref[:type] == "User" && ref[:id] != user_id

      notifications.create!(recipient_id: ref[:id], kind: :mention)
    end
  end

  def broadcast_created
    broadcast_append_to conversation,
                        target: "messages",
                        partial: "messages/message",
                        locals: { message: self }
  end
end
