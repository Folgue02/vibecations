# A place messages are exchanged. Three kinds:
#   general – the always-present channel of a vacation (all participants, never
#             locked)
#   thread  – a topic channel of a vacation (all participants, read-only once
#             the trip is finished)
#   direct  – a private 1:1 between two users (via conversation_participants).
#             Locks when they're neither friends nor sharing a trip.
# Channel membership is derived from the vacation's current participants, so a
# removed member loses access automatically and a new member gets full history.
class Conversation < ApplicationRecord
  # A thread someone starts belongs on everyone's Chat tab straight away — the
  # list of threads is part of the trip page, not of the chat frame.
  include BroadcastsTripRefresh

  belongs_to :vacation, optional: true
  belongs_to :created_by, class_name: "User", optional: true

  has_many :messages, dependent: :destroy
  has_many :conversation_participants, dependent: :destroy
  has_many :direct_members, through: :conversation_participants, source: :user
  has_many :conversation_reads, dependent: :destroy

  enum :kind, { direct: 0, general: 1, thread: 2 }

  validates :title, presence: true, if: :thread?
  validate :single_general_per_vacation, if: :general?

  # Find (or start) the direct conversation between two users.
  def self.find_or_create_direct(user_a, user_b)
    direct_between(user_a, user_b) || create_direct(user_a, user_b)
  end

  def self.direct_between(user_a, user_b)
    direct.joins(:conversation_participants)
          .where(conversation_participants: { user_id: [ user_a.id, user_b.id ] })
          .group("conversations.id")
          .having("COUNT(conversation_participants.id) = 2")
          .first
  end

  def self.create_direct(user_a, user_b)
    transaction do
      convo = create!(kind: :direct)
      convo.conversation_participants.create!(user: user_a)
      convo.conversation_participants.create!(user: user_b)
      convo
    end
  end

  def display_title
    general? ? "General" : title
  end

  # General stays open even after the trip is finished; threads go read-only when
  # finished; a DM is read-only when its two people can no longer message.
  def locked?
    if direct?
      !dm_open?
    else
      thread? && vacation&.finished?
    end
  end

  # A DM stays open while its two people are friends or share an accepted trip.
  def dm_open?
    a, b = direct_members.to_a
    a.present? && b.present? && a.can_dm_with?(b)
  end

  # Who may read/post. Channels: the vacation's current participants. DMs: the
  # two members.
  def participant?(user)
    return false if user.nil?

    if direct?
      conversation_participants.any? { |p| p.user_id == user.id }
    else
      vacation.present? && vacation.participant?(user)
    end
  end

  # The users who can be @mentioned here — the channel's participants, or the two
  # people in a DM.
  def participants
    direct? ? direct_members : (vacation&.participants || User.none)
  end

  # The other person in a DM (nil for channels). Uses loaded members when present.
  def other_participant(user)
    return nil unless direct?

    direct_members.detect { |u| u.id != user.id }
  end

  # A DM's title is the other person's name; channels use display_title.
  def title_for(user)
    direct? ? (other_participant(user)&.display_name || "Direct message") : display_title
  end

  # ---- Message paging -----------------------------------------------------
  # The newest page of messages, oldest-first for display. The full history is
  # never loaded at once — older messages are fetched on demand.
  def recent_messages
    message_page(messages)
  end

  # The page of messages immediately older than +before_id+, oldest-first.
  def messages_before(before_id)
    return [] if before_id.blank?

    message_page(messages.where("messages.id < ?", before_id))
  end

  # Whether any message older than +message+ still exists (drives "load earlier").
  def older_than?(message)
    return false if message.nil?

    messages.where("messages.id < ?", message.id).exists?
  end

  private

  def message_page(scope)
    scope.includes(user: { avatar_attachment: :blob }, message_references: :referenceable)
         .order(created_at: :desc)
         .limit(Message::PAGE_SIZE)
         .to_a
         .reverse
  end

  def single_general_per_vacation
    scope = Conversation.where(vacation_id: vacation_id, kind: :general)
    scope = scope.where.not(id: id) if persisted?
    errors.add(:base, "a general channel already exists for this vacation") if scope.exists?
  end
end
