class NotificationsController < ApplicationController
  def show
    @invitations = current_user.pending_vacation_invitations
    @friend_requests = current_user.pending_received_requests
  end
end
