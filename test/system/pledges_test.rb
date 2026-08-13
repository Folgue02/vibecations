require "application_system_test_case"

class PledgesTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach) # author alice, guide bob
    sign_in_as users(:bob)
  end

  test "a member makes a pledge and it shows in the funds tally" do
    visit vacation_path(@beach)
    click_button "Finances"

    within "#pledges" do
      fill_in "pledge-entry", with: "120"
      click_button "Add pledge"
    end

    assert_text "Your pledge was saved." # wait for the redirect to settle
    click_button "Finances"
    within "#pledges" do
      assert_text "€120.00" # the funds tally
      assert_button "Update" # the card now reflects an existing pledge
    end
  end

  test "percent mode converts against the budget" do
    @beach.update!(budget: 500)
    visit vacation_path(@beach)
    click_button "Finances"

    within "#pledges" do
      select "% of budget", from: "pledge-mode"
      fill_in "pledge-entry", with: "20"
      assert_text "= €100.00" # 20% of the 500 budget
    end
  end
end
