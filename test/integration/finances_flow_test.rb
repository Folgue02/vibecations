require "test_helper"

class FinancesFlowTest < ActionDispatch::IntegrationTest
  setup do
    @bob = users(:bob)     # guide
    @carol = users(:carol)
    @beach = vacations(:beach)
  end

  test "the funding card links each member to their profile" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in @bob
    get vacation_path(@beach, tab: "finances")
    assert_response :success

    # One link across the person's side of the row — avatar and name together,
    # the friends-page treatment. The amount stays outside it.
    assert_select "#funding a[href=?]", user_path(@carol), count: 1

    get user_path(@carol)
    assert_response :success
    # A non-friend's profile shows the public name, not the display name the
    # roster row carries — so identify it by the friend code.
    assert_select "h1", text: /##{@carol.friend_code}/
  end

  test "a guide can set the budget" do
    sign_in @bob
    patch vacation_budget_path(@beach), params: { vacation: { budget: "1500" } }
    assert_redirected_to vacation_path(@beach, tab: "finances")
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
    # ...but the group total (funds) still shows. It renders as a display figure,
    # whose minor units are their own span — hence the two halves.
    assert_match "€333", response.body
    assert_match ".33", response.body
  end

  test "the funding card states how far short of the target the group is" do
    @beach.update!(budget: 500)
    @beach.pledges.create!(user: @bob, amount: 200)
    sign_in @bob
    get vacation_path(@beach)
    assert_match "FUNDING", response.body.upcase
    assert_match "€300.00 short", response.body # 500 target − 200 pledged
    assert_match "pledged by 1 of 2", response.body
  end

  test "a manager sees the edit-target affordance; a tourist does not" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)

    sign_in @bob # guide
    get vacation_path(@beach)
    assert_match edit_vacation_budget_path(@beach), response.body

    sign_in @carol
    get vacation_path(@beach)
    assert_no_match(/#{Regexp.escape(edit_vacation_budget_path(@beach))}/, response.body)
    assert_match new_vacation_pledge_path(@beach), response.body # ...but she may still pledge
  end

  test "a finished trip shows no finance edit affordances at all" do
    @beach.update!(status: :finished)
    sign_in @beach.author
    get vacation_path(@beach)
    assert_no_match(/#{Regexp.escape(edit_vacation_budget_path(@beach))}/, response.body)
    assert_no_match(/#{Regexp.escape(new_vacation_pledge_path(@beach))}/, response.body)
  end

  test "the budget overlay opens with its presets and saves from it" do
    @beach.cost_lines.create!(category: :misc, amount: 1000, label: "Flights")
    sign_in @bob
    get edit_vacation_budget_path(@beach)
    assert_response :success
    assert_match "Save target", response.body
    assert_match "Plan cost", response.body
    assert_match "€1,100.00", response.body # a round number above the plan cost
  end

  test "the pledge overlay opens for any participant" do
    @beach.update!(budget: 400)
    @beach.pledges.create!(user: @beach.author, amount: 100)
    sign_in @bob
    get new_vacation_pledge_path(@beach)
    assert_response :success
    assert_match "Add pledge", response.body
    assert_match "€300.00", response.body # cover the rest: 400 target − 100 pledged
    assert_match "Match the target", response.body
  end

  test "the new-pledge sheet opens with an empty amount, and zero is refused" do
    sign_in @bob
    get new_vacation_pledge_path(@beach)
    field = Nokogiri::HTML5(response.body).at_css("input[name='pledge[amount]']")
    assert_nil field["value"], "a pledge you haven't made yet must show the placeholder, not a real 0"

    assert_no_difference -> { @beach.pledges.count } do
      post vacation_pledges_path(@beach), params: { pledge: { amount: "0" } }
    end
    assert_response :unprocessable_entity
  end

  # Funds, the count and the rows all read off the same set of people.
  test "removing a member takes their pledge out of the funding card" do
    @beach.update!(budget: 500)
    @beach.pledges.create!(user: @bob, amount: 300)

    sign_in @beach.author
    get vacation_path(@beach)
    assert_match "pledged by 1 of 2", response.body

    delete membership_path(memberships(:bob_in_beach))
    assert_equal 0, @beach.reload.funds

    get vacation_path(@beach)
    assert_match "pledged by 0 of 1", response.body
  end

  test "a tourist cannot open the budget overlay" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in @carol
    get edit_vacation_budget_path(@beach)
    assert_response :forbidden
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
    assert_redirected_to vacation_path(@beach, tab: "finances")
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
