class ReactionsController < ApplicationController
  # Whitelist of reactable types, mapped from the route's :reactable_type default.
  REACTABLES = { "Event" => Event, "Stay" => Stay }.freeze

  before_action :set_reactable

  # Set the current user's single reaction on the reactable: choosing a new one
  # switches, choosing the one they already hold removes it. Responds with a
  # Turbo Stream that swaps just this item's card.
  def toggle
    return head :forbidden unless @reactable.reactable?(current_user)

    key = params[:reaction].to_s
    return head :unprocessable_entity unless @reactable.class.reaction_keys.include?(key)

    current = @reactable.reactions.find_by(user: current_user)
    if current&.reaction == key
      current.destroy
    elsif current
      current.update(reaction: key)
    else
      @reactable.reactions.create(user: current_user, reaction: key)
    end

    @reactable.reload
    @manageable = @reactable.vacation.manages_events?(current_user)
    respond_to do |format|
      format.turbo_stream
      format.html { redirect_to vacation_path(@reactable.vacation, tab: @reactable.is_a?(Stay) ? "stays" : "events") }
    end
  end

  private

  def set_reactable
    klass = REACTABLES[params[:reactable_type]] or return head :bad_request
    @reactable = klass.find(params[:id])
    head :forbidden unless @reactable.vacation.participant?(current_user)
  end
end
