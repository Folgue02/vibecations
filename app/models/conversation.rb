# A place messages are exchanged. Three kinds:
#   general – the always-present channel of a vacation (all participants, never
#             locked)
#   thread  – a topic channel of a vacation (all participants, read-only once
#             the trip is finished)
#   direct  – a private 1:1 (added in a later phase)
# Channel membership is derived from the vacation's current participants, so a
# removed member loses access automatically and a new member gets full history.
class Conversation < ApplicationRecord
  belongs_to :vacation, optional: true
  belongs_to :created_by, class_name: "User", optional: true

  has_many :messages, dependent: :destroy

  enum :kind, { direct: 0, general: 1, thread: 2 }

  validates :title, presence: true, if: :thread?
  validate :single_general_per_vacation, if: :general?

  def display_title
    general? ? "General" : title
  end

  # General stays open even after the trip is finished; threads go read-only.
  def locked?
    thread? && vacation&.finished?
  end

  # Who may read/post. For channels this is the vacation's current participants.
  def participant?(user)
    return false if user.nil?

    vacation.present? && vacation.participant?(user)
  end

  private

  def single_general_per_vacation
    scope = Conversation.where(vacation_id: vacation_id, kind: :general)
    scope = scope.where.not(id: id) if persisted?
    errors.add(:base, "a general channel already exists for this vacation") if scope.exists?
  end
end
