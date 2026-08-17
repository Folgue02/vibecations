require "application_system_test_case"

# A trip-scoped URL opened directly (a pasted link, a mention, a map popup)
# renders the trip page with the overlay already open — and behaves from there
# exactly like a click-through would.
class DeepLinkOverlayTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach)
    @event = @beach.events.create!(name: "Colosseum", kind: :activity, created_by: users(:alice),
                                   starts_at: Time.zone.local(2026, 8, 2, 10))
    sign_in_as users(:bob) # guide
  end

  test "a deep-linked detail sheet sits over an intact trip page and can edit in place" do
    visit event_path(@event)

    assert_selector "dialog[open]", count: 1
    assert_selector "dialog[open] h2", text: "Colosseum"
    assert_selector "h1", text: @beach.name, visible: :all # the trip shell is behind it
    assert_selector "nav .section-link", text: "Stays", visible: :all

    # Edit replaces the sheet in the same frame rather than stacking a dialog.
    within("dialog[open]") { click_link "Edit" }
    assert_selector "dialog[open]", count: 1
    assert_selector "dialog[open] h2", text: "Edit event"
  end

  test "saving a deep-linked form closes the overlay for good instead of reopening it" do
    visit edit_event_path(@event)
    assert_selector "dialog[open]"

    within("dialog[open]") { fill_in "Name", with: "Colosseum tour" }
    click_button "Save activity"
    assert_text "Event updated"

    # The address bar was corrected to the trip, so the page refresh that follows
    # the save lands on the trip page — the overlay must not spring back open.
    assert_no_selector "dialog[open]"
    assert_equal vacation_path(@beach), URI.parse(page.current_url).path
    assert_text "Colosseum tour"
  end
end
