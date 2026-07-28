# A single chat message authored by a user in a conversation. On creation it is
# broadcast to everyone subscribed to the conversation's (signed) stream, so it
# appears live without a reload. The server is the source of truth — there is no
# optimistic client rendering.
class Message < ApplicationRecord
  # How many messages load at once (initial page and each "load earlier").
  PAGE_SIZE = 30

  belongs_to :conversation
  belongs_to :user

  validates :body, presence: true, length: { maximum: 5000 }

  after_create_commit :broadcast_created

  private

  def broadcast_created
    broadcast_append_to conversation,
                        target: "messages",
                        partial: "messages/message",
                        locals: { message: self }
  end
end
