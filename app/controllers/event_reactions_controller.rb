class EventReactionsController < ApplicationController
  before_action :set_event

  # Set the current user's single reaction on the event: choosing a new one
  # switches, choosing the one they already hold removes it. Responds with a
  # Turbo Stream that swaps just this event's card.
  def toggle
    return head :forbidden unless @event.reactable?(current_user)

    key = params[:reaction].to_s
    return head :unprocessable_entity unless EventReaction::REACTIONS.key?(key)

    current = @event.event_reactions.find_by(user: current_user)
    if current&.reaction == key
      current.destroy
    elsif current
      current.update(reaction: key)
    else
      @event.event_reactions.create(user: current_user, reaction: key)
    end

    @event.reload
    @manageable = @event.vacation.manages_events?(current_user)
    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to @event.vacation }
    end
  end

  private

  def set_event
    @event = Event.find(params[:id])
    head :forbidden unless @event.vacation.participant?(current_user)
  end
end
