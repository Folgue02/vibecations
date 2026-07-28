# Something that needs a user's attention. Today the only persisted kind is a
# chat @mention; vacation invitations and friend requests are still derived live
# from their own tables (see NotificationsController).
class Notification < ApplicationRecord
  belongs_to :recipient, class_name: "User"
  belongs_to :message

  enum :kind, { mention: 0 }

  scope :unread, -> { where(read_at: nil) }
end
