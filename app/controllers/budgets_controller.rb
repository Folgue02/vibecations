class BudgetsController < ApplicationController
  before_action :set_vacation
  before_action :require_finance_manager

  # The budget target + anonymity toggle are edited inline on the Finances tab
  # (no standalone page), so a save just returns there.
  def update
    if @vacation.update(budget_params)
      redirect_to vacation_path(@vacation, anchor: "finances"), notice: "Budget saved."
    else
      redirect_to vacation_path(@vacation, anchor: "finances"), alert: @vacation.errors.full_messages.to_sentence
    end
  end

  private

  def set_vacation
    @vacation = Vacation.find(params[:vacation_id])
  end

  def require_finance_manager
    head :forbidden unless @vacation.manages_finances?(current_user)
  end

  def budget_params
    params.require(:vacation).permit(:budget, :anonymous_pledges)
  end
end
