# Decides what a viewer may see on someone's profile. Two buckets — friend and
# non-friend — plus the viewer's own profile. The name is always public_name so
# an email can never leak.
class ProfilePresenter
  attr_reader :user, :viewer

  def initialize(user, viewer)
    @user = user
    @viewer = viewer
  end

  def own? = user == viewer
  def friend? = viewer.friends_with?(user)

  def name = user.public_name
  def bio = user.bio
  def preference_labels = user.preference_labels

  # Friend-gated info.
  def relationship_stats? = friend?
  def member_since_visible? = friend? || own?
  def member_since = user.created_at

  def shared_vacations
    @shared_vacations ||= viewer.shared_vacations_with(user).includes(:author).order(start_date: :desc)
  end

  def days_together = viewer.days_together_with(user)

  def common_friends
    @common_friends ||= viewer.common_friends_with(user).includes(avatar_attachment: :blob)
  end

  # Drives the friend button. Never reveals a request opt-out (a non-friend is
  # always "addable"; the create action silently drops it if they've opted out).
  def friendship_state
    return :self if own?
    return :friends if friend?

    if friendship&.pending?
      friendship.user_id == viewer.id ? :request_sent : :request_received
    else
      :addable
    end
  end

  def friendship
    @friendship ||= viewer.friendship_with(user)
  end
end
