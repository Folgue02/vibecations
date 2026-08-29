# What the app is willing to interrupt someone for, in one place.
#
# Three things, matching what the notification bell already shows — a mention, a
# trip invitation, a friend request. Everything else is deliberately absent:
# push is the app's only channel that reaches a person who is not using it, and
# the fastest way to have it silenced forever is to spend it on things that
# could have waited for the bell.
#
# Each check is "does this person want it", never "does this person have a
# device": WebPushDelivery already no-ops when there is nothing to send to.
class PushNotifier
  def self.invited(membership)
    recipient = membership.user
    return unless recipient&.push_on_invitation?

    PushNotificationJob.perform_later(
      recipient.id,
      title: "#{membership.invited_by&.display_name || 'Someone'} invited you on a trip",
      body: membership.vacation.name,
      path: "/notifications",
      tag: "invitation-#{membership.id}"
    )
  end

  def self.friend_requested(friendship)
    recipient = friendship.friend
    return unless recipient&.push_on_friend_request?

    PushNotificationJob.perform_later(
      recipient.id,
      title: "#{friendship.user.display_name} sent you a friend request",
      body: "Tap to accept or decline.",
      path: "/notifications",
      tag: "friend-request-#{friendship.id}"
    )
  end
end
