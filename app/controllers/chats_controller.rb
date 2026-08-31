# Chats: your direct conversations, and nothing else.
#
# This was half of People, which merged conversations and the address book into
# one list. The merge answered "who do I know" and "who am I talking to" with
# the same rows, and the two turned out to be different questions.
#
# The flaw the split has to avoid is the one the original Messages page had:
# there was no way to *start* a conversation from the page that listed them.
# Hence #new — a picker over everyone you may message.
class ChatsController < ApplicationController
  def index
    @chats = ChatList.for(current_user)
  end

  # The "＋ New" sheet. Offers friends and trip companions separately, because
  # "someone on your trip you never added" needs the trip named to make sense.
  def new
    @friends = current_user.friends.includes(avatar_attachment: :blob).order(:nickname, :email).to_a
    @companions = current_user.trip_companions
    render_picker
  end

  private

  def render_picker(status: :ok)
    @modal = { title: "New conversation", partial: "chats/picker", locals: {} }
    return render "shared/overlay", status: status if turbo_frame_request?

    @chats = ChatList.for(current_user)
    render :index, status: status
  end
end
