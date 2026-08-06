require "application_system_test_case"

class EventSuggestionsTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach) # author alice, guide bob
    @carol = users(:carol)
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
  end

  test "a tourist is offered Suggest place and activity affordances" do
    sign_in_as @carol
    visit vacation_path(@beach)
    click_button "Events"
    assert_link "Suggest place"
    assert_link "Suggest activity"
  end

  test "the guide sees suggestions and the filter hides/shows them" do
    @beach.events.create!(name: "Museum tour", starts_at: Time.zone.local(2026, 8, 2, 10))
    @beach.events.create!(name: "Beach picnic", status: :suggested, suggested_by: @carol,
                          starts_at: Time.zone.local(2026, 8, 2, 14))
    sign_in_as users(:bob) # guide
    visit vacation_path(@beach)
    click_button "Events"

    assert_text "Museum tour"
    assert_text "Beach picnic"
    assert_text "Suggested"  # chip on the proposal
    assert_button "Approve"  # a guide can act on it

    click_button "Approved"  # hide suggestions
    assert_text "Museum tour"
    assert_no_text "Beach picnic"

    click_button "Suggestions" # only suggestions
    assert_no_text "Museum tour"
    assert_text "Beach picnic"

    click_button "All"
    assert_text "Museum tour"
    assert_text "Beach picnic"
  end
end
