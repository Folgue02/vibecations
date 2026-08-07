class EventsController < ApplicationController
  before_action :set_vacation, only: [ :new, :create ]
  before_action :set_event, only: [ :show, :edit, :update, :destroy, :approve ]
  before_action :require_participant, only: :show
  before_action :require_contributor, only: [ :new, :create ]
  before_action :require_editor, only: [ :edit, :update, :destroy ]
  before_action :require_manager, only: :approve

  # A read-only detail page any participant can open, whether or not they may
  # edit it (the card only exposes editing). Reactors are preloaded so the
  # reaction breakdown renders without an N+1.
  def show
    @event = Event.includes(:children, reactions: :user).find(@event.id)
  end

  def new
    # Places and activities have separate "Add" entry points, so the kind is
    # fixed by the link (defaulting to activity). A pre-filled parent lets "add an
    # activity" on a place open the form already grouped under it; an
    # invalid/foreign parent_id is caught on save by the model's nesting rules.
    kind = params[:kind].presence_in(Event.kinds.keys) || "activity"
    @event = @vacation.events.build(kind: kind, parent_id: params[:parent_id])
  end

  # Any participant may add an event. A manager's is confirmed outright; a
  # tourist's comes in as a suggestion for the guides to approve.
  def create
    @event = @vacation.events.build(event_params)
    unless @vacation.manages_events?(current_user)
      @event.status = :suggested
      @event.suggested_by = current_user
    end

    if @event.save
      redirect_to @vacation, notice: @event.suggested? ? "Suggestion sent to the guides." : "Event added."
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
    redirect_to @vacation, notice: @event.suggested? ? "Suggestion dismissed." : "Event removed."
  end

  # A guide/author accepts a tourist's suggestion into the plan.
  def approve
    @event.update!(status: :confirmed)
    redirect_to @vacation, notice: "Suggestion approved."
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

  def require_contributor
    head :forbidden unless @vacation.can_add_content?(current_user)
  end

  def require_editor
    head :forbidden unless @event.editable_by?(current_user)
  end

  def require_manager
    head :forbidden unless @vacation.manages_events?(current_user)
  end

  def event_params
    params.require(:event).permit(
      :name, :emoji, :description, :kind, :location, :expected_price, :parent_id,
      :latitude, :longitude,
      :all_day, :start_on, :start_at_local, :end_mode, :duration_amount, :end_on, :end_at_local
    )
  end
end
