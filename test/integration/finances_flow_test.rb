require "test_helper"

class FinancesFlowTest < ActionDispatch::IntegrationTest
  setup do
    @bob = users(:bob)     # guide
    @carol = users(:carol)
    @beach = vacations(:beach)
  end

  test "a guide can set the budget" do
    sign_in @bob
    patch vacation_budget_path(@beach), params: { vacation: { budget: "1500" } }
    assert_redirected_to edit_vacation_budget_path(@beach)
    assert_equal 1500, @beach.reload.budget
  end

  test "a guide can add and remove an expense" do
    sign_in @bob
    assert_difference -> { @beach.expenses.count }, 1 do
      post vacation_expenses_path(@beach), params: { expense: { name: "Food", amount: "200" } }
    end
    assert_difference -> { Expense.count }, -1 do
      delete expense_path(@beach.expenses.last)
    end
  end

  test "a tourist cannot manage finances" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in @carol
    get edit_vacation_budget_path(@beach)
    assert_response :forbidden
    post vacation_expenses_path(@beach), params: { expense: { name: "X", amount: "5" } }
    assert_response :forbidden
  end
end
