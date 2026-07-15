class MembershipsController < ApplicationController
  before_action :set_vacation_for_create, only: :create
  before_action :set_membership, only: :destroy
  before_action :require_author

  # The author adds one of their friends to the vacation.
  def create
    friend = current_user.friends.find_by(id: params[:user_id])

    if friend.nil?
      redirect_to @vacation, alert: "You can only add your friends as members."
      return
    end

    membership = @vacation.memberships.build(user: friend)
    if membership.save
      redirect_to @vacation, notice: "#{friend.email} added to the vacation."
    else
      redirect_to @vacation, alert: membership.errors.full_messages.to_sentence
    end
  end

  def destroy
    @membership.destroy
    redirect_to @vacation, notice: "Member removed."
  end

  private

  def set_vacation_for_create
    @vacation = Vacation.find(params[:vacation_id])
  end

  def set_membership
    @membership = Membership.find(params[:id])
    @vacation = @membership.vacation
  end

  def require_author
    head :forbidden unless @vacation.author_id == current_user.id
  end
end
