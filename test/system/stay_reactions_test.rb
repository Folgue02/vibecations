require "application_system_test_case"

class StayReactionsTest < ApplicationSystemTestCase
  setup do
    @bob = users(:bob)         # accepted guide of the beach trip → a participant
    @beach = vacations(:beach) # planning by default
    @stay = @beach.stays.create!(name: "Seaside Villa", start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 3))
    sign_in_as @bob
  end

  test "picking a stay reaction updates the card in place" do
    visit vacation_path(@beach)
    click_button "Stays"

    within "#stay_#{@stay.id}" do
      click_button "React"
    end
    within "dialog[open]" do
      click_button "Cozy" # a stay-specific reaction
    end

    assert_selector "#stay_#{@stay.id}", text: "👍 1"
    assert_equal "cozy", @stay.reload.user_reaction(@bob)
  end

  test "the stay picker offers stay reactions, not event ones" do
    visit vacation_path(@beach)
    click_button "Stays"
    within "#stay_#{@stay.id}" do
      click_button "React"
    end
    within "dialog[open]" do
      assert_button "Cozy"
      assert_button "Dirty"
      assert_no_button "Fun" # that's an event reaction
    end
  end
end
