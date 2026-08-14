class TravelPlansController < ApplicationController
  before_action :set_vacation, only: :create
  before_action :set_travel_plan, only: [ :update, :destroy ]
  before_action :require_traveller

  # Any participant states their own arrival/departure. One plan per person, so
  # creating is an upsert on their own record.
  def create
    plan = @vacation.travel_plans.find_or_initialize_by(user: current_user)
    if plan.update(travel_params)
      redirect_to travel_tab, notice: "Your travel was saved."
    else
      redirect_to travel_tab, alert: plan.errors.full_messages.to_sentence
    end
  end

  def update
    return head :forbidden unless @travel_plan.user_id == current_user.id

    if @travel_plan.update(travel_params)
      redirect_to travel_tab, notice: "Your travel was updated."
    else
      redirect_to travel_tab, alert: @travel_plan.errors.full_messages.to_sentence
    end
  end

  def destroy
    return head :forbidden unless @travel_plan.user_id == current_user.id

    @travel_plan.destroy
    redirect_to travel_tab, notice: "Your travel was removed."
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
