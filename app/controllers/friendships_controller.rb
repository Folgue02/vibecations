class FriendshipsController < ApplicationController
  before_action :set_friendship, only: [ :accept, :reject, :destroy ]
  before_action :require_receiver, only: [ :accept, :reject ]
  before_action :require_participant, only: :destroy

  def index
    @friends = current_user.friends.includes(avatar_attachment: :blob)
    @received_requests = current_user.pending_received_requests
    @sent_requests = current_user.pending_sent_requests
  end

  def create
    code = params[:code].to_s.gsub(/\D/, "")
    other = code.length == 5 ? User.find_by(friend_code: code) : nil

    if other.nil?
      redirect_back fallback_location: friendships_path, alert: "No user found with that code."
    elsif other == current_user
      redirect_back fallback_location: friendships_path, alert: "That's your own code!"
    elsif !other.accepts_friend_requests?
      # The recipient opted out of friend requests. Silently drop it: create
      # nothing (so they're never notified) and show the sender the same
      # success as a real send (so the opt-out isn't revealed to them either).
      redirect_back fallback_location: friendships_path, notice: "Friend request sent to #{other.display_name}."
    else
      friendship = current_user.request_friendship(other)
      if friendship.persisted?
        PushNotifier.friend_requested(friendship)
        redirect_back fallback_location: friendships_path, notice: "Friend request sent to #{other.display_name}."
      else
        redirect_back fallback_location: friendships_path, alert: friendship.errors.full_messages.to_sentence
      end
    end
  end

  # The receiver accepts a pending request addressed to them.
  def accept
    @friendship.accepted!
    redirect_back fallback_location: friendships_path,
                  notice: "You are now friends with #{@friendship.user.display_name}."
  end

  # The receiver rejects a pending request addressed to them.
  def reject
    @friendship.rejected!
    redirect_back fallback_location: friendships_path, notice: "Friend request rejected."
  end

  # Either party removes the friendship (unfriend, cancel a sent request, or
  # dismiss a received one).
  def destroy
    @friendship.destroy
    redirect_back fallback_location: friendships_path, notice: "Friendship removed."
  end

  private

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
