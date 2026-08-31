class FriendshipsController < ApplicationController
  before_action :set_friendship, only: [ :accept, :reject, :destroy ]
  before_action :require_receiver, only: [ :accept, :reject ]
  before_action :require_participant, only: :destroy

  # The "＋ Add" sheet on People: send a request by code, or show your own so
  # someone can add you. Both are occasional, which is why neither is on the
  # page itself any more.
  def new
    render_add_sheet
  end

  def create
    code = params[:code].to_s.gsub(/\D/, "")
    other = code.length == 5 ? User.find_by(friend_code: code) : nil

    if other.nil?
      redirect_back fallback_location: people_path, alert: "No user found with that code."
    elsif other == current_user
      redirect_back fallback_location: people_path, alert: "That's your own code!"
    elsif !other.accepts_friend_requests?
      # The recipient opted out of friend requests. Silently drop it: create
      # nothing (so they're never notified) and show the sender the same
      # success as a real send (so the opt-out isn't revealed to them either).
      redirect_back fallback_location: people_path, notice: "Friend request sent to #{other.display_name}."
    else
      friendship = current_user.request_friendship(other)
      if friendship.persisted?
        PushNotifier.friend_requested(friendship)
        redirect_back fallback_location: people_path, notice: "Friend request sent to #{other.display_name}."
      else
        redirect_back fallback_location: people_path, alert: friendship.errors.full_messages.to_sentence
      end
    end
  end

  # The receiver accepts a pending request addressed to them.
  def accept
    @friendship.accepted!
    redirect_back fallback_location: people_path,
                  notice: "You are now friends with #{@friendship.user.display_name}."
  end

  # The receiver rejects a pending request addressed to them.
  def reject
    @friendship.rejected!
    redirect_back fallback_location: people_path, notice: "Friend request rejected."
  end

  # Either party removes the friendship (unfriend, cancel a sent request, or
  # dismiss a received one).
  def destroy
    @friendship.destroy
    redirect_back fallback_location: people_path, notice: "Friendship removed."
  end

  private

  def render_add_sheet(status: :ok)
    @modal = { title: "Add a friend", partial: "people/add_sheet", locals: {} }
    return render "shared/overlay", status: status if turbo_frame_request?

    # Direct navigation renders People with the sheet already open, so the
    # address works pasted into a browser as well as tapped.
    @people = PeopleList.for(current_user)
    render "people/index", status: status
  end

  def set_friendship
    @friendship = Friendship.find(params[:id])
  end

  def require_receiver
    head :forbidden unless @friendship.friend_id == current_user.id
  end

  def require_participant
    unless [ @friendship.user_id, @friendship.friend_id ].include?(current_user.id)
      head :forbidden
    end
  end
end
