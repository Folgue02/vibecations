class BudgetsController < ApplicationController
  before_action :set_vacation
  before_action :require_finance_manager

  # The "Set up finances" page: total budget + expense lines.
  def edit; end

  def update
    if @vacation.update(budget_params)
      redirect_to edit_vacation_budget_path(@vacation), notice: "Budget saved."
    else
      render :edit, status: :unprocessable_entity
    end
  end

  private

  def set_vacation
    @vacation = Vacation.find(params[:vacation_id])
  end

  def require_finance_manager
    head :forbidden unless @vacation.manages_events?(current_user)
  end

  def budget_params
    params.require(:vacation).permit(:budget)
  end
end
