# A single chat message authored by a user in a conversation. On creation it is
# broadcast to everyone subscribed to the conversation's (signed) stream, so it
# appears live without a reload. The server is the source of truth — there is no
# optimistic client rendering.
class Message < ApplicationRecord
  # Mention markers, and their parts. Sigils: @ user, # event, $ stay. Shared
  # with MessagesHelper, which renders the same markers as chips.
  MENTION_MARKER = /[@#$]\[(?:user|event|stay):\d+\]/
  MENTION_PARTS = /\A([@#$])\[(user|event|stay):(\d+)\]\z/
  MENTION_TYPES = { "user" => "User", "event" => "Event", "stay" => "Stay" }.freeze

  # How many messages load at once (initial page and each "load earlier").
  PAGE_SIZE = 30

  belongs_to :conversation, touch: true # bump the conversation so DM inboxes sort by recent activity
  belongs_to :user

  has_many :message_references, dependent: :destroy
  has_many :notifications, dependent: :destroy

  validates :body, presence: true, length: { maximum: 5000 }

  # The record a system (log) line is about — set by SystemMessage, never by a
  # user. System bodies aren't mention-parsed, so this is the only way one gets a
  # reference; it's fed to the same before_create hook typed mentions use, so the
  # MessageReference exists before the after_create_commit broadcast renders.
  attr_accessor :system_subject

  before_create :extract_mentions
  after_create :record_mentions
  # After the references exist, so plain_body can resolve them.
  after_create :push_direct_message
  after_create_commit :broadcast_created
  # A trip chat's unread badges live on the trip page, not in the chat frame. The
  # message itself arrives by append; only the counts around it need saying, and
  # they are said as badges rather than as "the whole trip changed" — a busy
  # conversation must not re-render a page for everyone on every line.
  after_create_commit :broadcast_unread_badges

  # The body as a person would read it: mention markers replaced by the names
  # they stand for. The stored body keeps canonical markers (@[user:4]) so a chip
  # survives a rename, which is right for the UI and unreadable anywhere plain —
  # a push notification that says "@[user:4]" being the proof.
  def plain_body
    refs = message_references.index_by { |r| [ r.referenceable_type, r.referenceable_id ] }
    body.to_s.gsub(MENTION_MARKER) do |marker|
      sigil, key, id = marker.match(MENTION_PARTS).captures
      ref = refs[[ MENTION_TYPES[key], id.to_i ]]
      next marker if ref.nil? # marker-shaped text someone typed, not a mention

      target = ref.referenceable
      "#{sigil}#{target ? (target.respond_to?(:display_name) ? target.display_name : target.name) : ref.label}"
    end
  end

  private

  # Rewrite typed mentions into canonical markers and stash the resolved refs.
  # System (log) lines are stored verbatim — no mention parsing — but may carry
  # one explicit subject reference (the event or stay the line is about).
  def extract_mentions
    return if conversation.nil?

    if system?
      @references = system_subject ? [ system_subject_reference ] : []
      return
    end

    self.body, @references = MentionParser.new(mention_entries).rewrite(body.to_s)
  end

  # A log line's subject, in the same shape MentionParser returns.
  def system_subject_reference
    { type: system_subject.class.name, id: system_subject.id, label: system_subject.name }
  end

  # Everything mentionable in this conversation: its people (@), plus — in a
  # vacation channel — the trip's events (#) and stays ($). DMs have no vacation,
  # so they only resolve @user mentions.
  def mention_entries
    entries = conversation.participants.map do |u|
      # Matched on display_name (that's what a reader sees and types), remembered
      # as public_name: the snapshot outlives the account, and display_name falls
      # back to the email for anyone without a nickname.
      { sigil: "@", type: "User", id: u.id, label: u.display_name,
        snapshot: u.public_name, code: u.friend_code }
    end
    if (vacation = conversation.vacation)
      vacation.events.each { |e| entries << { sigil: "#", type: "Event", id: e.id, label: e.name } }
      vacation.stays.each { |s| entries << { sigil: "$", type: "Stay", id: s.id, label: s.name } }
    end
    entries
  end

  # Persist a reference per mention — each with the target's name as it reads
  # now, so a chip survives the target being deleted — and notify each mentioned
  # user (but not yourself).
  def record_mentions
    Array(@references).each do |ref|
      message_references.create!(referenceable_type: ref[:type], referenceable_id: ref[:id], label: ref[:label])
      next unless ref[:type] == "User" && ref[:id] != user_id

      notifications.create!(recipient_id: ref[:id], kind: :mention)
      push_mention_to(ref[:id])
    end
  end

  # The bell already has it; this is the buzz in a pocket. Enqueued, never
  # inline: push is three round-trips to someone else's server, and no one
  # sending a message should wait for them.
  def push_mention_to(recipient_id)
    recipient = User.find_by(id: recipient_id)
    return unless recipient&.push_on_mention?

    PushNotificationJob.perform_later(
      recipient.id,
      title: "#{user.display_name} mentioned you",
      body: plain_body.truncate(120),
      path: conversation.vacation ? "/vacations/#{conversation.vacation_id}?tab=chat" : "/notifications",
      # One buzz per conversation: ten messages in a busy channel should replace
      # each other on the lock screen, not stack ten deep.
      tag: "conversation-#{conversation_id}"
    )
  end

  # A direct message needs no mention: it was addressed to one person by being
  # sent at all. Every other channel waits for an @, because a trip's chat is a
  # room you can catch up on and a DM is not.
  def push_direct_message
    return unless conversation.direct?

    # Queried rather than read off conversation.direct_members: that association
    # is cached on the conversation object, so a preference changed after it was
    # loaded would be ignored — and "I turned this off and it kept buzzing" is
    # the one bug a notification feature cannot afford.
    recipients = User.where(id: conversation.direct_members.select(:id))
                     .where.not(id: user_id)
                     .where(push_on_direct_message: true)

    recipients.each do |member|
      PushNotificationJob.perform_later(
        member.id,
        title: user.display_name,
        body: plain_body.truncate(120),
        path: "/conversations/#{conversation_id}",
        # One buzz per conversation: a burst of messages is one unread
        # conversation, not eight things to deal with.
        tag: "conversation-#{conversation_id}"
      )
    end
  end

  # Only trip chats have badges on a trip page; a direct message between two
  # friends changes nothing there. System log lines never count as unread, so
  # they move no badge either.
  def broadcast_unread_badges
    return if system?

    trip = conversation&.vacation
    ChatBadgesJob.perform_later(trip) if trip
  end

  def broadcast_created
    broadcast_append_to conversation,
                        target: "messages",
                        partial: "messages/message",
                        locals: { message: self }
  end
end
