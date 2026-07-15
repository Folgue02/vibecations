class EventsController < ApplicationController
  before_action :set_vacation, only: :create
  before_action :set_event, only: :destroy
  before_action :require_participant

  # Any participant (author or member) can add an event to the vacation.
  def create
    @event = @vacation.events.build(event_params)

    if @event.save
      redirect_to @vacation, notice: "Event added."
    else
      @events = @vacation.events.order(Arel.sql("scheduled_at IS NULL, scheduled_at ASC"))
      render "vacations/show", status: :unprocessable_entity
    end
  end

  def destroy
    @event.destroy
    redirect_to @vacation, notice: "Event removed."
  end

  private

  def set_vacation
    @vacation = Vacation.find(params[:vacation_id])
  end

  def set_event
    @event = Event.find(params[:id])
    @vacation = @event.vacation
  end

  def require_participant
    head :forbidden unless @vacation.participant?(current_user)
  end

  def event_params
    params.require(:event).permit(:name, :description, :kind, :scheduled_at, :expected_price)
  end
end
