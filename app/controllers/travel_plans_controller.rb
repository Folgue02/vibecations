class TravelPlansController < ApplicationController
  before_action :set_vacation, only: [ :new, :create ]
  before_action :set_travel_plan, only: [ :update, :destroy ]
  before_action :require_traveller

  # One plan per person, so "new" opens the current user's plan (existing or a
  # fresh build) in the modal — add and edit are the same upsert.
  def new
    @travel_plan = @vacation.travel_plans.find_or_initialize_by(user: current_user)
  end

  def create
    @travel_plan = @vacation.travel_plans.find_or_initialize_by(user: current_user)
    if @travel_plan.update(travel_params)
      respond_saved to: travel_tab, notice: "Your travel was saved."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def update
    return head :forbidden unless @travel_plan.user_id == current_user.id

    if @travel_plan.update(travel_params)
      respond_saved to: travel_tab, notice: "Your travel was updated."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def destroy
    return head :forbidden unless @travel_plan.user_id == current_user.id

    @travel_plan.destroy
    respond_saved to: travel_tab, notice: "Your travel was removed."
  end

  private

  def travel_tab
    vacation_path(@vacation, anchor: "travel")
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
  def require_traveller
    head :forbidden unless @vacation.participant?(current_user) && @vacation.travel_editable?
  end

  def travel_params
    params.require(:travel_plan).permit(
      :arrival_on, :arrival_time, :arrival_place, :arrival_latitude, :arrival_longitude,
      :departure_on, :departure_time, :departure_place, :departure_latitude, :departure_longitude
    )
  end
end
