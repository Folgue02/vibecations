# Push happens off the request: it is three HTTPS round-trips to somebody else's
# server, and nobody sending a chat message should wait for them.
class PushNotificationJob < ApplicationJob
  queue_as :default

  # Fire-and-forget by design — WebPushDelivery already swallows per-endpoint
  # failures, so a retry would only re-send what already worked.
  discard_on StandardError

  def perform(user_id, title:, body:, path: "/", tag: nil)
    user = User.find_by(id: user_id)
    return unless user

    WebPushDelivery.deliver(to: user, title: title, body: body, path: path, tag: tag)
  end
end
