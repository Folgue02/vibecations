# A browser saying "you may interrupt me", and later "stop".
#
# The endpoint identifies the browser, so there is no id to expose: unsubscribing
# posts the same endpoint back. Scoped to current_user throughout — a
# subscription is as personal as it gets.
class PushSubscriptionsController < ApplicationController
  def create
    # A PushSubscription serialises with its keys nested — { endpoint, keys:
    # { p256dh, auth } } — so accept that shape as well as the flat one. The
    # mismatch is invisible from the browser: it subscribes happily and nothing
    # is ever delivered.
    keys = params[:keys] || params
    PushSubscription.record(
      user: current_user,
      endpoint: params.require(:endpoint),
      p256dh: keys.require(:p256dh),
      auth: keys.require(:auth),
      label: params[:label].presence
    )
    head :created
  rescue ActiveRecord::RecordInvalid, ActionController::ParameterMissing
    head :unprocessable_entity
  end

  # Delivered inline rather than enqueued, and it reports what went wrong: the
  # whole point is to see the failure, which a fire-and-forget job would swallow.
  def test
    if current_user.push_subscriptions.none?
      return render json: { error: "This browser hasn't been allowed to notify you yet." },
                    status: :unprocessable_entity
    end

    WebPushDelivery.deliver(
      to: current_user,
      title: "Vibecations",
      body: "Push is working on this device.",
      path: "/settings/notifications"
    )
    head :no_content
  end

  # Idempotent: a browser that has already forgotten its subscription still gets
  # a clean answer, because "it is not there" is the outcome asked for.
  def destroy
    current_user.push_subscriptions.find_by(endpoint: params[:endpoint])&.destroy
    head :no_content
  end
end
