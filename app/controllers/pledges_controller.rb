class PledgesController < ApplicationController
  include TripPage

  before_action :set_vacation, only: [ :new, :create ]
  before_action :set_pledge, only: [ :update, :destroy ]
  before_action :require_pledger

  # One pledge per person, so "new" opens the current user's pledge (existing or
  # a fresh build) in the overlay — adding and changing are the same upsert.
  def new
    # Built off Pledge, not @vacation.pledges: an unsaved record in that
    # association leaks into the trip page this action renders under the sheet.
    @pledge = Pledge.find_or_initialize_by(vacation: @vacation, user: current_user)
    render_overlay helpers.pledge_form_modal(@vacation, @pledge)
  end

  # Any participant may pledge money toward the trip. A member has at most one
  # pledge, so creating is an upsert on their own record.
  def create
    @pledge = Pledge.find_or_initialize_by(vacation: @vacation, user: current_user)
    if @pledge.update(pledge_params)
      respond_saved to: finances_tab, notice: "Your pledge was saved."
    else
      render_overlay helpers.pledge_form_modal(@vacation, @pledge), status: :unprocessable_entity
    end
  end

  def update
    return head :forbidden unless @pledge.user_id == current_user.id

    if @pledge.update(pledge_params)
      respond_saved to: finances_tab, notice: "Your pledge was updated."
    else
      render_overlay helpers.pledge_form_modal(@vacation, @pledge), status: :unprocessable_entity
    end
  end

  def destroy
    return head :forbidden unless @pledge.user_id == current_user.id

    @pledge.destroy
    respond_saved to: finances_tab, notice: "Your pledge was removed."
  end

  private

  def finances_tab
    vacation_path(@vacation, anchor: "finances")
  end

  def set_vacation
    @vacation = Vacation.find(params[:vacation_id])
  end

  def set_pledge
    @pledge = Pledge.find(params[:id])
    @vacation = @pledge.vacation
  end

  # Any participant may pledge while finances are editable (planning or preplan,
  # and on-course unless the trip locks finances on start).
  def require_pledger
    head :forbidden unless @vacation.participant?(current_user) && @vacation.finances_editable?
  end

  def pledge_params
    params.require(:pledge).permit(:amount)
  end
end
