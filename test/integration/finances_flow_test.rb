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
    assert_redirected_to vacation_path(@beach, anchor: "finances")
    assert_equal 1500, @beach.reload.budget
  end

  test "anonymous pledges hide other members' amounts but keep the group total" do
    @beach.pledges.create!(user: @beach.author, amount: 111.11)
    @beach.pledges.create!(user: @bob, amount: 222.22)
    sign_in @beach.author

    get vacation_path(@beach)
    assert_match "222.22", response.body # another member's amount is visible by default

    @beach.update!(anonymous_pledges: true)
    get vacation_path(@beach)
    assert_no_match "222.22", response.body # ...now hidden
    assert_match "333.33", response.body    # ...but the group total (funds) still shows
  end

  test "the finances tab shows a funds-toward-budget progress bar" do
    @beach.update!(budget: 500)
    @beach.pledges.create!(user: @bob, amount: 200)
    sign_in @bob
    get vacation_path(@beach)
    assert_match "Funds toward budget", response.body
    assert_match "€300.00 to go", response.body # 500 target − 200 pledged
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

  test "a suggested activity's cost inflates neither the trip cost nor the place subtotal" do
    place = @beach.events.create!(name: "Rome", kind: :place, all_day: true,
                                  starts_at: Date.new(2026, 8, 2), ends_at: Date.new(2026, 8, 4))
    confirmed = place.children.create!(name: "Colosseum", kind: :activity, vacation: @beach,
                                       starts_at: Time.zone.local(2026, 8, 2, 10))
    confirmed.cost_lines.create!(category: :tickets, amount: 50)
    suggested = place.children.create!(name: "Extra tour", kind: :activity, vacation: @beach,
                                       starts_at: Time.zone.local(2026, 8, 3, 10),
                                       status: :suggested, suggested_by: @carol)
    suggested.cost_lines.create!(category: :food, amount: 30)

    assert_equal 50, @beach.reload.cost # the suggested $30 is excluded

    sign_in @bob
    get vacation_path(@beach)
    assert_no_match(/€80\.00/, response.body) # the inflated (50 + 30) subtotal must not appear
  end

  test "money renders in the trip's chosen currency" do
    @beach.update!(currency: "USD")
    @beach.cost_lines.create!(category: :misc, amount: 40, label: "Taxi")
    sign_in @bob
    get vacation_path(@beach)
    assert_match "$40.00", response.body     # USD symbol
    assert_no_match(/€40\.00/, response.body) # not the default euro
  end

  test "a general vacation-level cost line counts toward the trip cost" do
    @beach.cost_lines.create!(category: :misc, amount: 75, label: "Travel insurance")
    assert_equal 75, @beach.cost
  end

  test "author or guide can set the budget during preplan" do
    @beach.update!(status: :preplan)
    sign_in @bob # guide
    patch vacation_budget_path(@beach), params: { vacation: { budget: "800" } }
    assert_redirected_to vacation_path(@beach, anchor: "finances")
    assert_equal 800, @beach.reload.budget
  end

  test "a tourist cannot set the budget" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in @carol
    patch vacation_budget_path(@beach), params: { vacation: { budget: "50" } }
    assert_response :forbidden
    assert_nil @beach.reload.budget
  end
end
