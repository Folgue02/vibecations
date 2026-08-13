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

  test "an event's itemised cost lines count toward the trip cost" do
    sign_in @bob
    post vacation_events_path(@beach), params: {
      event: { name: "Museum", kind: "activity", cost_lines_attributes: {
        "0" => { category: "tickets", amount: "20" },
        "1" => { category: "food", amount: "10" }
      } }
    }
    event = @beach.events.order(:created_at).last
    assert_equal 30, event.cost_lines_total
    assert_equal 30, @beach.reload.cost
  end

  test "a general vacation-level cost line counts toward the trip cost" do
    @beach.cost_lines.create!(category: :misc, amount: 75, label: "Travel insurance")
    assert_equal 75, @beach.cost
  end

  test "a tourist cannot manage finances" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in @carol
    get edit_vacation_budget_path(@beach)
    assert_response :forbidden
  end
end
