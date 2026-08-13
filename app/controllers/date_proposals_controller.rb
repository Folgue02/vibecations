class DateProposalsController < ApplicationController
  before_action :set_vacation, only: :create
  before_action :set_proposal, only: [ :update, :destroy, :vote, :lock_in ]
  before_action :require_preplan_participant

  # Any participant may propose their one candidate date range.
  def create
    proposal = @vacation.date_proposals.build(proposal_params.merge(proposed_by: current_user))
    if proposal.save
      redirect_to dates_tab, notice: "Your dates were proposed."
    else
      redirect_to dates_tab, alert: proposal.errors.full_messages.to_sentence
    end
  end

  # The proposer edits their own option. Any real change **resets its votes** —
  # people voted on a different range/note.
  def update
    return head :forbidden unless @proposal.proposed_by_id == current_user.id

    @proposal.assign_attributes(proposal_params)
    changed = @proposal.changed?
    if @proposal.save
      @proposal.votes.destroy_all if changed
      redirect_to dates_tab, notice: changed ? "Your dates were updated (votes reset)." : "Your dates were updated."
    else
      redirect_to dates_tab, alert: @proposal.errors.full_messages.to_sentence
    end
  end

  # The proposer or the author may remove it.
  def destroy
    return head :forbidden unless removable?

    @proposal.destroy
    redirect_to dates_tab, notice: "Date option removed."
  end

  # Single-choice vote (toggles / moves — see Votable).
  def vote
    @proposal.toggle_vote(current_user)
    redirect_to dates_tab
  end

  # The author locks in the winning range, setting the trip's dates.
  def lock_in
    return head :forbidden unless @vacation.author?(current_user)

    @vacation.update!(start_date: @proposal.start_date, end_date: @proposal.end_date)
    SystemMessage.post(@vacation, current_user, "locked in the dates: #{date_range(@proposal)}")
    redirect_to dates_tab, notice: "Dates locked in."
  end

  private

  def dates_tab
    vacation_path(@vacation, anchor: "dates")
  end

  def set_vacation
    @vacation = Vacation.find(params[:vacation_id])
  end

  def set_proposal
    @proposal = DateProposal.find(params[:id])
    @vacation = @proposal.vacation
  end

  def require_preplan_participant
    head :forbidden unless @vacation.preplan? && @vacation.participant?(current_user)
  end

  def removable?
    @vacation.author?(current_user) || @proposal.proposed_by_id == current_user.id
  end

  def date_range(proposal)
    "#{proposal.start_date.strftime('%b %-d')} – #{proposal.end_date.strftime('%b %-d, %Y')} (#{proposal.days} #{'day'.pluralize(proposal.days)})"
  end

  def proposal_params
    params.require(:date_proposal).permit(:start_date, :end_date, :note)
  end
end
