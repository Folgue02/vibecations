class TravelPlansController < ApplicationController
  include TripPage

  before_action :set_vacation, only: [ :new, :create ]
  before_action :set_travel_plan, only: [ :show, :update, :destroy ]
  before_action :require_traveller, except: :show
  # Reading a pass only needs you to be on the trip: travel_editable? is about
  # *writing*, and a finished trip's pins must still open.
  before_action :require_participant, only: :show

  # Somebody's boarding pass, on its own. Opened from a travel pin on the map:
  # following that pin as a normal navigation used to land on the Travel tab,
  # which is a page about everyone rather than the leg you tapped.
  def show
    render_overlay({
      tab: "travel",
      title: "#{@travel_plan.user.display_name}'s travel",
      partial: "travel_plans/ticket",
      locals: { plan: @travel_plan, you: @travel_plan.user_id == current_user.id }
    })
  end

  # One plan per person, so "new" opens the current user's plan (existing or a
  # fresh build) in the modal — add and edit are the same upsert.
  def new
    # Initialized off TravelPlan, not @vacation.travel_plans: an unsaved record in
    # that association leaks into the trip page this action now renders.
    @travel_plan = TravelPlan.find_or_initialize_by(vacation: @vacation, user: current_user)
    render_overlay travel_modal
  end

  def create
    @travel_plan = TravelPlan.find_or_initialize_by(vacation: @vacation, user: current_user)
    if @travel_plan.update(travel_params)
      respond_saved to: travel_tab, notice: "Your travel was saved."
    else
      render_overlay travel_modal, status: :unprocessable_entity
    end
  end

  def update
    return head :forbidden unless @travel_plan.user_id == current_user.id

    if @travel_plan.update(travel_params)
      respond_saved to: travel_tab, notice: "Your travel was updated."
    else
      render_overlay travel_modal, status: :unprocessable_entity
    end
  end

  def destroy
    return head :forbidden unless @travel_plan.user_id == current_user.id

    @travel_plan.destroy
    respond_saved to: travel_tab, notice: "Your travel was removed."
  end

  private

  # Add and edit are the same upsert, so they share one overlay.
  def travel_modal
    { title: "Your arrival & departure", tab: "travel", partial: "travel_plans/form",
      locals: { vacation: @vacation, travel_plan: @travel_plan } }
  end

  def travel_tab
    vacation_path(@vacation, tab: "travel")
  end

  def set_vacation
    @vacation = Vacation.find(params[:vacation_id])
  end

  def set_travel_plan
    @travel_plan = TravelPlan.find(params[:id])
    @vacation = @travel_plan.vacation
  end

  # A participant may manage their own travel while travel is editable (planning,
  # and on-course unless the trip locks travel on start).
  def require_participant
    head :forbidden unless @vacation.participant?(current_user)
  end

  def require_traveller
    head :forbidden unless @vacation.participant?(current_user) && @vacation.travel_editable?
  end

  def travel_params
    params.require(:travel_plan).permit(
      :arrival_state, :arrival_on, :arrival_time, :arrival_place, :arrival_mode,
      :arrival_reference, :arrival_note, :arrival_latitude, :arrival_longitude,
      :departure_state, :departure_on, :departure_time, :departure_place, :departure_mode,
      :departure_reference, :departure_note, :departure_latitude, :departure_longitude
    )
  end
end
