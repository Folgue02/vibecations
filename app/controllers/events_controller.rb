class EventsController < ApplicationController
  before_action :set_vacation, only: [ :new, :create ]
  before_action :set_event, only: [ :edit, :update, :destroy ]
  before_action :require_event_manager

  def new
    @event = @vacation.events.build
  end

  # The author and guides may add events; tourists can only view them.
  def create
    @event = @vacation.events.build(event_params)

    if @event.save
      redirect_to @vacation, notice: "Event added."
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
    @event.populate_schedule_form
  end

  def update
    if @event.update(event_params)
      redirect_to @vacation, notice: "Event updated."
    else
      render :edit, status: :unprocessable_entity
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

  def require_event_manager
    head :forbidden unless @vacation.manages_events?(current_user)
  end

  def event_params
    params.require(:event).permit(
      :name, :emoji, :description, :kind, :location, :expected_price,
      :all_day, :start_on, :start_at_local, :end_mode, :duration_amount, :end_on, :end_at_local
    )
  end
end
