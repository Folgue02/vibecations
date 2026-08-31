# Friends: the roster, adding by code, and requests in flight.
#
# The other half of the People split. Everything here is about *who you know*;
# talking to them is Chats. The one crossing point is the ⋯ menu's "Message",
# because the person is in front of you and making you go and find them again
# would be silly.
class FriendsController < ApplicationController
  def index
    @friends = current_user.friends.includes(avatar_attachment: :blob).order(:nickname, :email).to_a
    @received_requests = current_user.pending_received_requests.to_a
    @sent_requests = current_user.pending_sent_requests.to_a
    # Which friends you have never messaged — a row says so, because "you have
    # never spoken" is the useful thing to know about a name on this page.
    @talked_to = Conversation.direct
                             .joins(:conversation_participants)
                             .where(conversation_participants: { user_id: @friends.map(&:id) })
                             .where(id: current_user.direct_conversations.select(:id))
                             .pluck("conversation_participants.user_id").to_set
  end
end
