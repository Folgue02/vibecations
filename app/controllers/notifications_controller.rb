class NotificationsController < ApplicationController
  def show
    @invitations = current_user.pending_vacation_invitations
    @friend_requests = current_user.pending_received_requests
    @mentions = current_user.recent_mentions.to_a
    # Count what's unread before clearing it, so the tab can badge new mentions.
    @unread_mentions = current_user.notifications.mention.unread.count
    # Opening the centre counts the mentions as seen, clearing the bell.
    current_user.notifications.mention.unread.update_all(read_at: Time.current)
  end
end
