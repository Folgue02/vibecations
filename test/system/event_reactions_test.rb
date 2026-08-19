require "application_system_test_case"

class EventReactionsTest < ApplicationSystemTestCase
  setup do
    @bob = users(:bob)         # accepted guide of the beach trip → a participant
    @beach = vacations(:beach) # planning by default
    @event = events(:snorkeling)
    sign_in_as @bob
  end

  test "picking a reaction updates the card in place" do
    visit vacation_path(@beach)
    click_button "Events" # the trip page lands on Home

    within "#event_#{@event.id}" do
      click_button "React"
    end
    within "dialog[open]" do
      click_button "Fun"
    end

    # Turbo Stream replaces just this card; the summary now shows one positive.
    assert_selector "#event_#{@event.id}", text: "👍 1"
    assert_equal "fun", @event.reload.user_reaction(@bob)
  end

  test "choosing the held reaction again removes it" do
    @event.reactions.create!(user: @bob, reaction: "fun")
    visit vacation_path(@beach)
    click_button "Events" # the trip page lands on Home
    assert_selector "#event_#{@event.id}", text: "👍 1"

    within "#event_#{@event.id}" do
      click_button "Fun" # the trigger reflects the current pick
    end
    within "dialog[open]" do
      click_button "Fun"
    end

    assert_no_selector "#event_#{@event.id}", text: "👍 1"
    assert_nil @event.reload.user_reaction(@bob)
  end
end
