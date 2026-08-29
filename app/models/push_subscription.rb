# One browser that has agreed to be interrupted.
#
# The endpoint is an address the browser's own push service gave us (Google's
# for Chrome, Mozilla's for Firefox, Apple's for Safari) — there is no third
# party of ours involved, and nothing to pay. The two keys encrypt the payload
# so the push service can carry it without being able to read it.
#
# Subscriptions go stale on their own: a browser reinstalled, permission
# revoked, a phone reset. The push service answers 404 or 410 for those, and
# WebPushDelivery deletes them — a dead endpoint that is never cleaned up is
# retried forever.
class PushSubscription < ApplicationRecord
  belongs_to :user

  validates :endpoint, presence: true, uniqueness: true, length: { maximum: 500 }
  validates :p256dh, :auth, presence: true

  # Re-subscribing the same browser must land on the same row: browsers hand
  # back the same endpoint, and a second row would deliver the same buzz twice.
  def self.record(user:, endpoint:, p256dh:, auth:, label: nil)
    subscription = find_or_initialize_by(endpoint: endpoint)
    subscription.update!(user: user, p256dh: p256dh, auth: auth, label: label)
    subscription
  end
end
