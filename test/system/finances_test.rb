require "application_system_test_case"

class FinancesTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach) # author alice, guide bob
    @bob = users(:bob)
    @carol = users(:carol)
  end

  test "a manager sets the budget target from the overlay, with a preset filling the amount" do
    @beach.cost_lines.create!(category: :misc, amount: 1000, label: "Flights")
    sign_in_as @bob
    visit vacation_path(@beach)
    click_button "Finances"

    click_link "Edit target"
    assert_selector "dialog[open]"
    click_button "Plan cost" # the preset chip fills the amount field
    assert_field "vacation[budget]", with: "1000"

    within("dialog[open]") { click_button "Save target" }
    assert_text "Budget saved."

    click_button "Finances"
    assert_text "of €1,000.00 target"
    assert_equal 1000, @beach.reload.budget
  end

  test "a tourist adds a general cost, and it lands in the trip's total" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in_as @carol
    visit vacation_path(@beach)
    click_button "Finances"

    within("#general-costs") { click_link "Add a cost" }
    assert_selector "dialog[open]"
    fill_in "cost_line[amount]", with: "40"
    select "Shopping", from: "cost_line[category]"
    fill_in "cost_line[label]", with: "Craft supplies"
    within("dialog[open]") { click_button "Add cost" }
    assert_text "Cost added."

    click_button "Finances"
    within("#general-costs") do
      assert_text "Craft supplies"
      assert_text "Shopping · #{@carol.display_name}" # whose line it is
      assert_text "€40.00"
    end
    # It is the trip's money now — counted with everything else, no approval step.
    assert_equal 40, @beach.reload.cost.to_i

    # Her own line, so she has the way back in; editing it moves the number.
    within("#general-costs") { click_link "Craft supplies" }
    fill_in "cost_line[amount]", with: "55"
    within("dialog[open]") { click_button "Save cost" }
    # The card, not the flash: the toast dismisses itself, so asserting on it
    # races the timer.
    within("#general-costs") { assert_text "€55.00" }
    assert_equal 55, @beach.cost_lines.reload.sole.amount.to_i
  end

  test "someone else's general cost is visible but has no way in" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    @beach.cost_lines.create!(category: :misc, amount: 15, label: "Group gift",
                              created_by: users(:alice))
    sign_in_as @carol
    visit vacation_path(@beach)
    click_button "Finances"

    within("#general-costs") do
      assert_text "Group gift"
      assert_no_link "Group gift"
      assert_link "Add a cost" # she can still add her own
    end
  end

  test "a member pledges from the funding card, then changes and removes it" do
    @beach.update!(budget: 500)
    sign_in_as @bob
    visit vacation_path(@beach)
    click_button "Finances"

    find("#funding a[href$='/pledges/new']").click
    assert_selector "dialog[open]"
    fill_in "pledge[amount]", with: "120"
    within("dialog[open]") { click_button "Add pledge" }
    assert_text "Your pledge was saved."

    click_button "Finances"
    within("#funding") { assert_text "€120" } # the funds figure
    assert_equal 120, @beach.pledges.find_by(user: @bob).amount

    # Reopening is the same overlay, now an update — and it can be removed.
    find("#funding a[href$='/pledges/new']").click
    assert_field "pledge[amount]", with: "120"
    click_button "Cover the rest" # preset: your 120 plus the 380 still short of the 500 target
    within("dialog[open]") { click_button "Update pledge" }
    assert_text "Your pledge was updated."
    assert_equal 500, @beach.pledges.find_by(user: @bob).amount

    click_button "Finances"
    find("#funding a[href$='/pledges/new']").click
    accept_confirm { within("dialog[open]") { click_button "Remove" } }
    assert_no_selector "dialog[open]"
    # The toast proves the refresh landed; assert it with visible: :all, since it
    # animates through opacity 0 and auto-dismisses (see UI_PATTERNS gotchas).
    assert_selector ".toast", text: "Your pledge was removed.", visible: :all

    click_button "Finances"
    within("#funding") { assert_text "Say what you'll put in" } # the row invites a pledge again
    assert_nil @beach.pledges.find_by(user: @bob)
  end

  test "a tourist may pledge but never sees the budget affordance" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in_as @carol
    visit vacation_path(@beach)
    click_button "Finances"

    assert_no_link "Edit target"
    assert_selector "#funding a[href$='/pledges/new']"
  end

  test "a finished trip's finances are read-only" do
    @beach.pledges.create!(user: @bob, amount: 90)
    @beach.update!(status: :finished)
    sign_in_as @bob
    visit vacation_path(@beach)
    click_button "Finances"

    assert_no_link "Edit target"
    assert_no_selector "#funding a[href$='/pledges/new']"
    within("#funding") { assert_text "€90.00" } # still stated, just not editable
  end
end
