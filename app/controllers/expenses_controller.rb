class ExpensesController < ApplicationController
  before_action :set_vacation, only: :create
  before_action :set_expense, only: :destroy
  before_action :require_finance_manager

  def create
    @expense = @vacation.expenses.build(expense_params)
    if @expense.save
      redirect_to edit_vacation_budget_path(@vacation), notice: "Expense added."
    else
      redirect_to edit_vacation_budget_path(@vacation), alert: @expense.errors.full_messages.to_sentence
    end
  end

  def destroy
    @expense.destroy
    redirect_to edit_vacation_budget_path(@vacation), notice: "Expense removed."
  end

  private

  def set_vacation
    @vacation = Vacation.find(params[:vacation_id])
  end

  def set_expense
    @expense = Expense.find(params[:id])
    @vacation = @expense.vacation
  end

  def require_finance_manager
    head :forbidden unless @vacation.manages_events?(current_user)
  end

  def expense_params
    params.require(:expense).permit(:name, :amount)
  end
end
