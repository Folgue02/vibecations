class PledgesController < ApplicationController
  before_action :set_vacation, only: :create
  before_action :set_pledge, only: [ :update, :destroy ]
  before_action :require_pledger

  # Any participant may pledge money toward the trip. A member has at most one
  # pledge, so creating is an upsert on their own record.
  def create
    pledge = @vacation.pledges.find_or_initialize_by(user: current_user)
    pledge.amount = pledge_params[:amount]
    if pledge.save
      redirect_to finances_tab, notice: "Your pledge was saved."
    else
      redirect_to finances_tab, alert: pledge.errors.full_messages.to_sentence
    end
  end

  def update
    return head :forbidden unless @pledge.user_id == current_user.id

    if @pledge.update(pledge_params)
      redirect_to finances_tab, notice: "Your pledge was updated."
    else
      redirect_to finances_tab, alert: @pledge.errors.full_messages.to_sentence
    end
  end

  def destroy
    return head :forbidden unless @pledge.user_id == current_user.id

    @pledge.destroy
    redirect_to finances_tab, notice: "Your pledge was removed."
  end

  private

  def finances_tab
    vacation_path(@vacation, anchor: @vacation.preplan? ? "funding" : "finances")
  end

  def set_vacation
    @vacation = Vacation.find(params[:vacation_id])
  end

  def set_pledge
    @pledge = Pledge.find(params[:id])
    @vacation = @pledge.vacation
  end

  # Any participant may pledge while the trip is still open (planning or preplan);
  # once finished, finances are read-only.
  def require_pledger
    head :forbidden unless @vacation.participant?(current_user) && !@vacation.finished?
  end

  def pledge_params
    params.require(:pledge).permit(:amount)
  end
end
