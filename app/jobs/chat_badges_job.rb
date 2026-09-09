# Sends every participant of a trip their own unread badges. Out of the request
# because it renders once per person — small, but not the poster's problem.
class ChatBadgesJob < ApplicationJob
  queue_as :default

  def perform(vacation)
    ChatBadges.for(vacation).broadcast_all
  end
end
