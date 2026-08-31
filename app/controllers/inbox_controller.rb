# Everything waiting for an answer, in one scroll.
#
# This was the Notifications page, behind three tabs — and each tab usually held
# one item, so the tabs were three doors into mostly empty rooms. They are groups
# now, and a group with nothing in it simply isn't rendered: you see everything
# at once, and never tap into nothing.
class InboxController < ApplicationController
  def show
    @invitations = current_user.pending_vacation_invitations
    @friend_requests = current_user.pending_received_requests
    @mentions = current_user.recent_mentions.to_a
    # Counted before clearing, so the top bar can badge what arrived while the
    # page was elsewhere.
    @unread_mentions = current_user.notifications.mention.unread.count
    # Opening the inbox is reading it.
    current_user.notifications.mention.unread.update_all(read_at: Time.current)
  end
end
