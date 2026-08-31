class User < ApplicationRecord
  # Include default devise modules. Others available are:
  # :confirmable, :lockable, :timeoutable, :trackable and :omniauthable
  devise :database_authenticatable, :registerable,
         :recoverable, :rememberable, :validatable

  # Selectable UI themes, in display order. See the settings page and the
  # [data-theme] token definitions in app/assets/tailwind/application.css.
  THEMES = %w[light dark sakura sakura_night dark_sakura tropical deep_sea sunset].freeze

  # Which of those are dark. Not derivable from the name — `tropical` and
  # `sunset` are both dark — so it is a list, kept here beside THEMES because the
  # two have to move together. The map's basemap reads it (MapsHelper#map_tile_url):
  # a bright map inside a dark shell is the one thing on the Map tab that never
  # belonged to it. A test checks this against each theme's own --bg-base.
  DARK_THEMES = %w[dark sakura_night dark_sakura tropical deep_sea sunset].freeze

  # Self-declared "vibe" tags shown on the profile (key => labelled emoji).
  VIBES = {
    "relaxing"    => "🌴 Relaxing",
    "adventurous" => "🧗 Adventurous",
    "exotic"      => "🏝️ Exotic",
    "cultural"    => "🏛️ Cultural",
    "nature"      => "🌲 Nature",
    "party"       => "🎉 Party",
    "foodie"      => "🍜 Foodie",
    "roadtrip"    => "🚗 Road trips",
    "budget"      => "💸 Budget",
    "luxury"      => "✨ Luxury"
  }.freeze

  # Vibe tags are stored as a JSON array of VIBES keys.
  serialize :preferences, coder: JSON, type: Array

  validates :theme, inclusion: { in: THEMES }

  def dark_theme? = DARK_THEMES.include?(theme)
  validates :nickname, length: { maximum: 40 }, allow_blank: true
  validates :friend_code, presence: true, uniqueness: true
  validates :bio, length: { maximum: 300 }, allow_blank: true
  validate :preferences_are_known

  # Profiles are addressed by friend code, not by sequential id.
  def to_param = friend_code

  # A short, shareable code others use to send friend requests (see
  # FriendshipsController). Assigned once, on creation.
  before_validation :assign_friend_code, on: :create
  before_save :normalize_nickname
  before_validation :normalize_preferences

  # Square profile picture, served at its original size (no image processor
  # required — see the banner_photo note on Vacation).
  include ImageValidatable
  has_one_attached :avatar
  validates_image :avatar

  # Name shown wherever this user appears; email is kept private and only used
  # as a fallback until a nickname is set.
  def display_name
    nickname.presence || email
  end

  # Name safe to show to people who aren't already friends (e.g. someone you've
  # sent a request to via their code). Never reveals the email; falls back to
  # the friend code the sender already knows.
  def public_name
    nickname.presence || "User ##{friend_code}"
  end

  def self.generate_friend_code
    loop do
      code = format("%05d", SecureRandom.random_number(100_000))
      return code unless exists?(friend_code: code)
    end
  end

  # Friend requests this user sent / received. Friendship is directional in the
  # table but conceptually mutual once accepted (see #friends).
  has_many :friendships, dependent: :destroy
  has_many :received_friendships, class_name: "Friendship",
           foreign_key: :friend_id, inverse_of: :friend, dependent: :destroy

  # Vacations this user owns, and the ones they belong to as an accepted member.
  has_many :vacations, foreign_key: :author_id, inverse_of: :author, dependent: :destroy
  has_many :memberships, dependent: :destroy
  has_many :reactions, dependent: :destroy
  has_many :messages, dependent: :destroy
  has_many :conversation_reads, dependent: :destroy
  # Browsers this person has allowed to interrupt them. Plural: a phone and a
  # laptop are separate subscriptions.
  has_many :push_subscriptions, dependent: :destroy
  has_many :notifications, foreign_key: :recipient_id, inverse_of: :recipient, dependent: :destroy
  has_many :accepted_memberships, -> { accepted }, class_name: "Membership"
  has_many :joined_vacations, through: :accepted_memberships, source: :vacation
  # Invitations this user sent to others; keep the records but drop the pointer
  # if the inviter is deleted.
  has_many :sent_invitations, class_name: "Membership",
           foreign_key: :invited_by_id, inverse_of: :invited_by, dependent: :nullify

  # General costs this user added to other people's trips. Keep the line, drop the
  # pointer: the money belongs to the trip, not to them, and deleting the row
  # would silently change what that trip costs everyone else. (Lines on their own
  # trips go with the trip, above.) Without this, closing an account raises a
  # foreign-key violation.
  has_many :general_costs, class_name: "CostLine", foreign_key: :created_by_id,
           inverse_of: :created_by, dependent: :nullify

  # Pending vacation invitations awaiting this user's answer.
  def pending_vacation_invitations
    memberships.pending.includes(:vacation, :invited_by)
  end

  # Count of things needing attention (vacation invites + friend requests +
  # unread chat mentions), surfaced by the navbar bell.
  def pending_notifications_count
    memberships.pending.count + received_friendships.pending.count + notifications.unread.count
  end

  # Recent chat mentions, newest first, with what's needed to render them.
  def recent_mentions(limit = 30)
    notifications.mention
                 .includes(message: [ :user, { message_references: :referenceable }, { conversation: :vacation } ])
                 .order(created_at: :desc)
                 .limit(limit)
  end

  # Users connected to this one through an accepted friendship, in either
  # direction.
  def friends
    User.where(id: accepted_friend_ids)
  end

  # Pending requests this user still needs to answer.
  def pending_received_requests
    received_friendships.pending.includes(user: { avatar_attachment: :blob })
  end

  # Requests this user has sent that are still awaiting an answer.
  def pending_sent_requests
    friendships.pending.includes(friend: { avatar_attachment: :blob })
  end

  # The friendship record between this user and +other+ in either direction,
  # if one exists.
  def friendship_with(other)
    Friendship.find_by(user: self, friend: other) ||
      Friendship.find_by(user: other, friend: self)
  end

  def friends_with?(other)
    friendship_with(other)&.accepted? || false
  end

  # A DM can be started/kept open with friends, or with people you share an
  # accepted vacation with.
  def can_dm_with?(other)
    return false if other.nil? || other == self

    friends_with?(other) || shares_vacation_with?(other)
  end

  def shares_vacation_with?(other)
    return false if other.nil?

    (participating_vacation_ids & other.participating_vacation_ids).any?
  end

  # Vacations this user takes part in — as author or accepted member.
  def participating_vacation_ids
    vacations.ids | joined_vacations.ids
  end

  # People on your trips who are not your friends. They can message you and you
  # them (see #can_dm_with?), so the "new conversation" picker has to offer them
  # — a trip companion you never added is exactly who you need to reach about
  # the trip. Returned with the trip that connects you, because their name alone
  # doesn't say why they are on the list.
  def trip_companions
    trip_ids = participating_vacation_ids
    return {} if trip_ids.empty?

    friend_ids = friends.ids
    companions = {}
    Vacation.where(id: trip_ids).includes(:author, accepted_memberships: :user).find_each do |vacation|
      ([ vacation.author ] + vacation.accepted_memberships.map(&:user)).compact.uniq.each do |person|
        next if person.id == id || friend_ids.include?(person.id)

        companions[person] ||= vacation
      end
    end
    companions
  end

  # ---- Profile ------------------------------------------------------------

  # Labelled vibe tags this user has selected, in catalog order.
  def preference_labels
    VIBES.values_at(*Array(preferences)).compact
  end

  # Vacations both users take part in.
  def shared_vacations_with(other)
    return Vacation.none if other.nil?

    Vacation.where(id: participating_vacation_ids & other.participating_vacation_ids)
  end

  # Days spent together across shared trips — full span for finished trips, up
  # to today for on-course ones, none for still-planning ones (see
  # Vacation#days_spent).
  def days_together_with(other)
    shared_vacations_with(other).sum(&:days_spent)
  end

  # Friends both users have in common.
  def common_friends_with(other)
    return User.none if other.nil?

    User.where(id: friends.ids & other.friends.ids)
  end

  # This user's direct conversations, most recently active first.
  def direct_conversations
    Conversation.direct
                .joins(:conversation_participants)
                .where(conversation_participants: { user_id: id })
                .includes(conversation_participants: { user: { avatar_attachment: :blob } })
                .order(updated_at: :desc)
  end

  # Total unread messages across this user's direct conversations — the number
  # badged on the navbar Messages icon.
  def unread_direct_count
    ids = Conversation.direct
                      .joins(:conversation_participants)
                      .where(conversation_participants: { user_id: id })
                      .pluck(:id)
    ConversationRead.unread_counts(self, ids).values.sum
  end

  # Build and persist a pending friend request toward +other+. Returns the
  # (unsaved, error-carrying) Friendship if a relationship already exists in
  # either direction, so the caller can surface why nothing was sent.
  def request_friendship(other)
    friendship = friendships.build(friend: other, status: :pending)

    if friendship_with(other)
      friendship.errors.add(:base, "You already have a friendship or pending request with #{other.email}.")
    else
      friendship.save
    end

    friendship
  end

  private

  def assign_friend_code
    self.friend_code ||= self.class.generate_friend_code
  end

  def normalize_nickname
    self.nickname = nickname.presence&.strip
  end

  # Drop the blank the checkbox helper submits (and any dupes) before validating.
  def normalize_preferences
    self.preferences = Array(preferences).compact_blank.uniq
  end

  def preferences_are_known
    unknown = Array(preferences) - VIBES.keys
    errors.add(:preferences, "contains unknown tags: #{unknown.join(', ')}") if unknown.any?
  end

  def accepted_friend_ids
    friendships.accepted.pluck(:friend_id) +
      received_friendships.accepted.pluck(:user_id)
  end
end
