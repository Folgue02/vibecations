class VacationSettingsController < ApplicationController
  before_action :set_vacation
  before_action :require_author

  # The trip's config window: preferences that alter how its modules behave.
  def edit; end

  def update
    if @vacation.update(settings_params)
      redirect_to vacation_path(@vacation), notice: "Settings saved."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def set_vacation
    @vacation = Vacation.find(params[:vacation_id])
  end

  # Settings define the trip's rules, so only the author edits them.
  def require_author
    head :forbidden unless @vacation.can_administer?(current_user)
  end

  def settings_params
    params.require(:vacation).permit(
      :lock_finances_when_started, :lock_itinerary_when_started, :lock_travel_when_started,
      :allow_suggestions, :reactions_enabled, :anonymous_pledges, :currency,
      :invite_policy, :guides_manage_lifecycle, :guides_appoint_guides
    )
  end
end
