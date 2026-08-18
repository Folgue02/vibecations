class BudgetsController < ApplicationController
  include TripPage

  before_action :set_vacation
  before_action :require_finance_manager

  # The budget target has no page of its own: it is edited in an overlay over
  # the Finances panel, exactly like a stay's form (see TripPage#render_overlay).
  def edit
    render_overlay helpers.budget_form_modal(@vacation)
  end

  def update
    if @vacation.update(budget_params)
      respond_saved to: finances_tab, notice: "Budget saved."
    else
      render_overlay helpers.budget_form_modal(@vacation), status: :unprocessable_entity
    end
  end

  private

  def finances_tab
    vacation_path(@vacation, anchor: "finances")
  end

  def set_vacation
    @vacation = Vacation.find(params[:vacation_id])
  end

  def require_finance_manager
    head :forbidden unless @vacation.manages_finances?(current_user)
  end

  def budget_params
    params.require(:vacation).permit(:budget)
  end
end
