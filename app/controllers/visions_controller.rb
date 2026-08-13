class VisionsController < ApplicationController
  before_action :set_vacation, only: :create
  before_action :set_vision, only: [ :update, :destroy, :vote, :lock_in ]
  before_action :require_preplan_participant

  # Any participant may pitch their one vision for the trip.
  def create
    vision = @vacation.visions.build(vision_params.merge(proposed_by: current_user))
    if vision.save
      redirect_to vision_tab, notice: "Your vision was added."
    else
      redirect_to vision_tab, alert: vision.errors.full_messages.to_sentence
    end
  end

  # The proposer edits their own vision. Any real change **resets its votes**.
  def update
    return head :forbidden unless @vision.proposed_by_id == current_user.id

    @vision.assign_attributes(vision_params)
    changed = @vision.changed?
    if @vision.save
      @vision.votes.destroy_all if changed
      redirect_to vision_tab, notice: changed ? "Your vision was updated (votes reset)." : "Your vision was updated."
    else
      redirect_to vision_tab, alert: @vision.errors.full_messages.to_sentence
    end
  end

  # The proposer or the author may remove it.
  def destroy
    return head :forbidden unless removable?

    @vision.destroy
    redirect_to vision_tab, notice: "Vision removed."
  end

  # Single-choice vote (toggles / moves — see Votable).
  def vote
    @vision.toggle_vote(current_user)
    redirect_to vision_tab
  end

  # The author locks in the winning vision as the trip's description.
  def lock_in
    return head :forbidden unless @vacation.author?(current_user)

    @vacation.update!(description: @vision.body)
    SystemMessage.post(@vacation, current_user, "locked in the trip's vision")
    redirect_to vision_tab, notice: "Vision locked in."
  end

  private

  def vision_tab
    vacation_path(@vacation, anchor: "vision")
  end

  def set_vacation
    @vacation = Vacation.find(params[:vacation_id])
  end

  def set_vision
    @vision = Vision.find(params[:id])
    @vacation = @vision.vacation
  end

  def require_preplan_participant
    head :forbidden unless @vacation.preplan? && @vacation.participant?(current_user)
  end

  def removable?
    @vacation.author?(current_user) || @vision.proposed_by_id == current_user.id
  end

  def vision_params
    params.require(:vision).permit(:body)
  end
end
