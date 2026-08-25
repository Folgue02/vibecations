require "test_helper"

class GeneralCostsFlowTest < ActionDispatch::IntegrationTest
  setup do
    @beach = vacations(:beach) # author alice, guide bob
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
  end

  def tourist!
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
  end

  test "anyone on the trip adds a general cost, and it counts straight away" do
    tourist!
    before = @beach.cost.to_f
    sign_in @carol

    assert_difference -> { @beach.cost_lines.count }, 1 do
      post vacation_general_costs_path(@beach),
           params: { cost_line: { category: "shopping", label: "Craft supplies", amount: "40" } }
    end
    assert_redirected_to vacation_path(@beach, tab: "finances")

    line = @beach.cost_lines.order(:id).last
    assert_equal "Craft supplies", line.label
    assert_equal "shopping", line.category
    # Recorded against the person who added it — nobody has to remember whose it is.
    assert_equal @carol, line.created_by
    # No confirmation step: a vacation-level line counts the moment it is saved.
    assert_equal before + 40, @beach.reload.cost.to_f
  end

  test "its author edits and removes it" do
    tourist!
    sign_in @carol
    post vacation_general_costs_path(@beach), params: { cost_line: { category: "misc", amount: "10" } }
    line = @beach.cost_lines.order(:id).last

    patch general_cost_path(line), params: { cost_line: { category: "misc", label: "Insurance", amount: "25" } }
    assert_equal 25, line.reload.amount.to_i
    assert_equal "Insurance", line.label

    assert_difference -> { @beach.cost_lines.count }, -1 do
      delete general_cost_path(line)
    end
  end

  test "someone else's line is not yours to change" do
    tourist!
    mine = @beach.cost_lines.create!(category: :misc, amount: 30, created_by: @alice)
    sign_in @carol

    patch general_cost_path(mine), params: { cost_line: { amount: "0" } }
    assert_response :forbidden
    assert_equal 30, mine.reload.amount.to_i

    delete general_cost_path(mine)
    assert_response :forbidden
  end

  test "a finance manager can change anyone's line" do
    tourist!
    theirs = @beach.cost_lines.create!(category: :misc, amount: 30, created_by: @carol)
    sign_in @bob # guide

    patch general_cost_path(theirs), params: { cost_line: { category: "misc", amount: "12" } }
    assert_equal 12, theirs.reload.amount.to_i
  end

  test "a non-participant cannot add one" do
    sign_in @carol # not on this trip
    post vacation_general_costs_path(@beach), params: { cost_line: { category: "misc", amount: "5" } }
    assert_response :forbidden
  end

  test "an event's cost line is not reachable through this resource" do
    event = @beach.events.create!(name: "Museum", kind: :activity)
    line = event.cost_lines.create!(category: :tickets, amount: 10)
    sign_in @alice

    patch general_cost_path(line), params: { cost_line: { amount: "99" } }
    assert_response :not_found
    assert_equal 10, line.reload.amount.to_i
  end

  test "general costs work in preplan, where there is no itinerary yet" do
    @beach.update!(status: :preplan)
    sign_in @bob

    assert_difference -> { @beach.cost_lines.count }, 1 do
      post vacation_general_costs_path(@beach), params: { cost_line: { category: "shopping", amount: "18" } }
    end
    get vacation_path(@beach, tab: "finances")
    assert_response :success
    assert_select "#general-costs"
  end

  test "the panel lists lines and offers the way in only to the people who have one" do
    tourist!
    mine = @beach.cost_lines.create!(category: :shopping, amount: 40, label: "Craft supplies", created_by: @carol)
    theirs = @beach.cost_lines.create!(category: :misc, amount: 15, label: "Group gift", created_by: @alice)

    sign_in @carol
    get vacation_path(@beach, tab: "finances")
    assert_select "#general-costs", /Craft supplies/
    # Everyone can add; only her own line is hers to change.
    assert_select "a[href=?]", new_vacation_general_cost_path(@beach)
    assert_select "a[href=?]", edit_general_cost_path(mine)
    assert_select "a[href=?]", edit_general_cost_path(theirs), false
  end

  test "a blank amount is refused rather than saved as nothing" do
    sign_in @alice
    assert_no_difference -> { @beach.cost_lines.count } do
      post vacation_general_costs_path(@beach), params: { cost_line: { category: "misc", amount: "" } }
    end
    assert_response :unprocessable_entity
  end
end
