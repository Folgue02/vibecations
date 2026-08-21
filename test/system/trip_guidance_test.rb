require "application_system_test_case"

# The guidance block's two behaviours a request test can't see: the row really
# switches panel (it's a trip_tab_link_to, so a plain click is taken by the tabs
# controller), and "Hide tips" — the one form on Home — really writes the
# preference and comes back to the trip.
class TripGuidanceTest < ApplicationSystemTestCase
  setup do
    @alice = users(:alice)
    @carol = users(:carol)
    @beach = vacations(:beach)
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted, invited_by: @alice)
  end

  test "a guidance row opens the tab that owns it, in place" do
    sign_in_as @carol
    visit vacation_path(@beach)
    assert_selector "[data-home-card=guidance]", text: /\S/

    page.execute_script("window.__stayedPut = true")
    within("[data-home-card=guidance]") { click_link "Share your arrival" }

    assert_selector "[data-tabs-target='panel'][data-tab-name='travel']", visible: true
    assert page.evaluate_script("window.__stayedPut"), "the row navigated instead of switching panel"
  end

  test "hiding tips from Home comes back to the trip with them gone" do
    sign_in_as @carol
    visit vacation_path(@beach)
    assert_selector "[data-home-card=guidance]"

    find("[data-guidance-dismiss]").click

    assert_selector "[data-home-card=guidance-dismissed]", text: /hidden on all your trips/
    assert_no_selector "[data-home-card=guidance]"
    assert @carol.reload.hide_trip_tips?
    # Still on the trip, on Home.
    assert_selector ".trip-hero"
  end

  test "the settings switch brings them back" do
    @carol.update!(hide_trip_tips: true)
    sign_in_as @carol
    visit settings_path

    check "show_trip_tips"
    click_button "Save changes"
    assert_text "Tips are back on."

    visit vacation_path(@beach)
    assert_selector "[data-home-card=guidance]"
  end

  test "a row whose tab can't render on desktop keeps its text and loses its link" do
    # Hiding it outright would mean a desktop reader is never told the thing, and
    # the block's content would differ by viewport width — which nothing else on
    # Home does.
    @beach.memberships.destroy_all
    Friendship.create!(user: @alice, friend: users(:bob), status: :accepted) # somebody to invite
    sign_in_as @alice
    visit vacation_path(@beach)

    assert_selector "[data-home-card='guidance']", text: "Invite the rest of the group"
    assert_selector "[data-home-card='guidance']", text: "Use + Add in the members list"
    assert_no_selector "[data-home-card='guidance'] a[href*='tab=members']", visible: true
  end
end
