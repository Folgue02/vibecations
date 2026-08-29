# Sends one notification to every browser a person has subscribed.
#
# Never raises at the caller: a push that fails must not take down the thing it
# was reporting on — a chat message still has to save when someone's phone is
# unreachable. Failures are swallowed per subscription, exactly as SystemMessage
# treats its chat lines.
#
# Configured entirely by three env vars (see docs/SETUP.md). With none set this
# is a no-op, so development and the test suite are silent without stubbing.
class WebPushDelivery
  # A dead endpoint is not an error to retry — it is a subscription to delete.
  GONE = [ 404, 410 ].freeze

  def self.configured?
    ENV["VAPID_PUBLIC_KEY"].present? && ENV["VAPID_PRIVATE_KEY"].present?
  end

  # +to+ is a User. +path+ is where a tap should land them.
  def self.deliver(to:, title:, body:, path: "/", tag: nil)
    return unless configured?

    payload = { title: title, body: body, path: path, tag: tag }.compact.to_json
    to.push_subscriptions.each { |subscription| push(subscription, payload) }
  end

  def self.push(subscription, payload)
    WebPush.payload_send(
      message: payload,
      endpoint: subscription.endpoint,
      p256dh: subscription.p256dh,
      auth: subscription.auth,
      vapid: {
        subject: ENV.fetch("VAPID_SUBJECT", "mailto:support@example.com"),
        public_key: ENV["VAPID_PUBLIC_KEY"],
        private_key: ENV["VAPID_PRIVATE_KEY"]
      }
    )
  rescue WebPush::ExpiredSubscription, WebPush::InvalidSubscription
    subscription.destroy
  rescue WebPush::ResponseError => e
    subscription.destroy if GONE.include?(e.response&.code.to_i)
    Rails.logger.info("[push] #{e.class}: #{e.message}")
  rescue StandardError => e
    Rails.logger.info("[push] #{e.class}: #{e.message}")
  end
  private_class_method :push
end
