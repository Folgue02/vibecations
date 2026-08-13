class MembershipsController < ApplicationController
  before_action :set_vacation, only: :create
  before_action :set_membership, only: [ :update, :destroy, :accept, :reject ]

  # Invite one of the current user's friends to the vacation with a role. This
  # creates a pending invitation the friend must accept. Guides may invite only
  # tourists; the author may invite either role.
  def create
    role = Membership.roles.key?(params[:role]) ? params[:role] : "tourist"

    return head :forbidden unless allowed_to_invite?(role)

    friend = current_user.friends.find_by(id: params[:user_id])
    if friend.nil?
      return redirect_to @vacation, alert: "You can only invite your friends."
    end

    membership = @vacation.memberships.build(
      user: friend, role: role, status: :pending, invited_by: current_user
    )
    if membership.save
      redirect_to @vacation, notice: "Invitation sent to #{friend.display_name}."
    else
      redirect_to @vacation, alert: membership.errors.full_messages.to_sentence
    end
  end

  # Change a member's role. Promoting to guide follows #can_appoint_guides?;
  # demoting a guide back to tourist stays author-only.
  def update
    return head :forbidden unless allowed_to_set_role?(role_param)

    if @membership.update(role: role_param)
      redirect_to @vacation, notice: "#{@membership.user.display_name} is now a #{@membership.role_label.downcase}."
    else
      redirect_to @vacation, alert: "Couldn't change the role."
    end
  end

  # The author removes a member or cancels an invitation; a member can also
  # remove themselves (leave / decline).
  def destroy
    return head :forbidden unless @vacation.author?(current_user) || own_membership?

    member = @membership.user
    @membership.destroy
    if own_membership? && !@vacation.author?(current_user)
      SystemMessage.post(@vacation, current_user, "left the trip")
      redirect_to vacations_path, notice: "You left #{@vacation.name}."
    else
      SystemMessage.post(@vacation, current_user, "removed #{member.display_name} from the trip")
      redirect_to @vacation, notice: "Member removed."
    end
  end

  # The invitee accepts a pending invitation and joins the vacation.
  def accept
    return head :forbidden unless own_membership?

    @membership.accepted!
    SystemMessage.post(@vacation, current_user, "joined the trip")
    redirect_to @vacation, notice: "You joined #{@vacation.name}."
  end

  # The invitee declines a pending invitation.
  def reject
    return head :forbidden unless own_membership?

    @membership.destroy
    redirect_back fallback_location: vacations_path, notice: "Invitation to #{@vacation.name} declined."
  end

  private

  def set_vacation
    @vacation = Vacation.find(params[:vacation_id])
  end

  def set_membership
    @membership = Membership.find(params[:id])
    @vacation = @membership.vacation
  end

  def own_membership?
    @membership.user_id == current_user.id
  end

  # Promotion to guide follows the appoint-guides policy; demotion is author-only.
  def allowed_to_set_role?(target_role)
    if target_role == "guide"
      @vacation.can_appoint_guides?(current_user)
    else
      @vacation.author?(current_user)
    end
  end

  def allowed_to_invite?(role)
    return false unless @vacation.editable?

    if role == "guide"
      @vacation.can_appoint_guides?(current_user)
    else
      @vacation.can_add_members?(current_user)
    end
  end

  def role_param
    params.require(:membership).permit(:role)[:role]
  end
end
