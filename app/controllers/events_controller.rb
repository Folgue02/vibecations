class EventsController < ApplicationController
  include TripPage

  before_action :set_vacation, only: [ :new, :create ]
  before_action :set_event, only: [ :show, :edit, :update, :destroy, :approve ]
  before_action :require_participant, only: :show
  before_action :require_contributor, only: [ :new, :create ]
  before_action :require_editor, only: [ :edit, :update, :destroy ]
  before_action :require_manager, only: :approve

  # A read-only detail sheet any participant can open, whether or not they may
  # edit it (the card only exposes editing). Reactors are preloaded so the
  # reaction breakdown renders without an N+1. Direct navigation gets the trip
  # page with the sheet open — see TripPage#render_overlay.
  def show
    @event = Event.includes(:children, reactions: :user).find(@event.id)
    render_overlay helpers.event_sheet_modal(@event)
  end

  def new
    # Places and activities have separate "Add" entry points, so the kind is
    # fixed by the link (defaulting to activity). A pre-filled parent lets "add an
    # activity" on a place open the form already grouped under it; an
    # invalid/foreign parent_id is caught on save by the model's nesting rules.
    kind = params[:kind].presence_in(Event.kinds.keys) || "activity"
    # Built off Event, not @vacation.events: an unsaved record in that
    # association leaks into the trip page this action now renders (the warnings
    # walk vacation.stays / .events and would trip over its blank dates).
    @event = Event.new(vacation: @vacation, kind: kind, parent_id: params[:parent_id])
    @event.cost_lines.build # a starter row for the inline cost editor
    render_overlay new_modal
  end

  # Any participant may add an event. A manager's is confirmed outright; a
  # tourist's comes in as a suggestion for the guides to approve. A manager can
  # also opt to add an activity *as a suggestion* (params[:suggest]) so that a
  # still-suggested parent place isn't approved along with it.
  def create
    @event = Event.new(event_params)
    @event.vacation = @vacation
    @event.created_by = current_user
    as_suggestion = !@vacation.manages_events?(current_user) || params[:suggest].present?
    if as_suggestion
      @event.status = :suggested
      @event.suggested_by = current_user
    end

    # A manager confirming an activity under a still-suggested place approves that
    # place too — a confirmed activity can't live inside an unapproved container.
    place = @event.parent
    approve_place = @event.confirmed? && place&.suggested?

    saved = ActiveRecord::Base.transaction do
      @event.save && (!approve_place || place.update!(status: :confirmed))
    end

    if saved
      noun = @event.place? ? "place" : "activity"
      SystemMessage.post(@vacation, current_user, "#{@event.suggested? ? 'suggested' : 'added'} the #{noun}", subject: @event)
      SystemMessage.post(@vacation, current_user, "approved the place", subject: place) if approve_place
      respond_saved to: vacation_path(@vacation, tab: "events"), notice: create_notice(approve_place ? place : nil)
    else
      render_overlay new_modal, status: :unprocessable_entity
    end
  end

  def edit
    @event.populate_schedule_form
    # A starter row when there are no costs yet, matching #new — the sheet's
    # "+ Cost" shortcut lands here and should offer a field to type in rather
    # than making you press "Add cost" first. Safe on the trip-page render: an
    # unsaved line with a nil amount contributes 0 and is dropped on save.
    @event.cost_lines.build if @event.cost_lines.empty?
    render_overlay helpers.event_edit_modal(@event)
  end

  def update
    if @event.update(event_params)
      respond_saved to: vacation_path(@vacation, tab: "events"), notice: "Event updated."
    else
      render_overlay helpers.event_edit_modal(@event), status: :unprocessable_entity
    end
  end

  def destroy
    noun = @event.place? ? "place" : "activity"
    phrase = @event.suggested? ? "removed the suggested #{noun}" : "removed the #{noun}"
    name = @event.name
    @event.destroy
    # No subject: the record is gone, so a reference would render a broken chip
    # on the one line whose point is that the thing no longer exists.
    SystemMessage.post(@vacation, current_user, "#{phrase} “#{name}”")
    redirect_to vacation_path(@vacation, tab: "events"), notice: @event.suggested? ? "Suggestion dismissed." : "Event removed."
  end

  # A guide/author accepts a tourist's suggestion into the plan.
  def approve
    @event.update!(status: :confirmed)
    SystemMessage.post(@vacation, current_user, "approved the #{@event.place? ? 'place' : 'activity'}", subject: @event)
    redirect_to vacation_path(@vacation, tab: "events"), notice: "Suggestion approved."
  end

  private

  def new_modal
    helpers.event_form_modal(@vacation, @event, suggest: params[:suggest])
  end

  # Flash for a freshly created event; +approved_place+ is the parent place that
  # got approved as a side effect, if any.
  def create_notice(approved_place)
    return "Suggestion sent to the guides." if @event.suggested?
    return "Event added." if approved_place.nil?

    "Activity added, and “#{approved_place.name}” approved."
  end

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
      :name, :emoji, :description, :kind, :location, :parent_id,
      :latitude, :longitude,
      :start_on, :start_time, :start_at_local, :end_time, :end_mode, :duration_amount, :end_on, :end_at_local,
      cost_lines_attributes: [ :id, :category, :label, :amount, :_destroy ]
    )
  end
end
