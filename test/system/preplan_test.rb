require "application_system_test_case"

class PreplanTest < ApplicationSystemTestCase
  test "starting an idea from the index creates a dateless trip" do
    sign_in_as users(:alice)
    visit vacations_path
    click_link "Start an idea"
    fill_in "Name", with: "Mystery trip"
    click_button "Create idea"

    assert_text "Mystery trip"
    assert_text "Idea" # status badge
    assert_text "Dates to be decided"
    assert_selector "[data-tabs-target='tab'][data-tab-name='dates']" # a Dates tab
    assert_selector "[data-tabs-target='tab'][data-tab-name='vision']" # a Vision tab
    assert_selector "aside", text: "Members" # the members side panel stays
  end

  test "preplan has a Finances tab where the author sets a budget and members pledge" do
    alice = users(:alice)
    trip = alice.vacations.create!(name: "Someday", status: :preplan)
    sign_in_as alice
    visit vacation_path(trip)

    click_button "Finances"
    click_link "Edit target"
    fill_in "vacation[budget]", with: "900"
    within("dialog[open]") { click_button "Save target" }
    assert_text "Budget saved."

    click_button "Finances"
    find("#funding a[href$='/pledges/new']").click
    fill_in "pledge[amount]", with: "60"
    within("dialog[open]") { click_button "Add pledge" }
    assert_text "Your pledge was saved."

    click_button "Finances"
    within("#funding") { assert_text "€60" } # the funds figure reflects the pledge
  end

  test "a date proposal renders a calendar with the day count, and voting toggles" do
    alice = users(:alice)
    bob = users(:bob)
    trip = alice.vacations.create!(name: "Someday", status: :preplan)
    trip.memberships.create!(user: bob, role: :tourist, status: :accepted)
    trip.date_proposals.create!(proposed_by: bob, start_date: Date.new(2026, 9, 1), end_date: Date.new(2026, 9, 7))
    sign_in_as alice # Alice sees Bob's proposal as an "others" card she can vote on

    visit vacation_path(trip)
    click_button "Dates" # the trip page lands on Home
    assert_text "September 2026"                                                    # calendar page
    assert_selector "[data-tabs-target='panel'][data-tab-name='dates']", text: "7"  # inclusive day count

    find("button[title='Vote for these dates']").click
    assert_selector "button[title='Remove your vote']", text: "1"
  end

  test "you can create your own date proposal from its card" do
    alice = users(:alice)
    trip = alice.vacations.create!(name: "Someday", status: :preplan)
    sign_in_as alice

    visit vacation_path(trip)
    click_button "Dates" # the trip page lands on Home
    # Native date inputs are awkward to type into via Selenium — set them directly.
    page.execute_script(<<~JS)
      document.querySelector("#your-date-proposal input[name='date_proposal[start_date]']").value = "2026-09-10"
      document.querySelector("#your-date-proposal input[name='date_proposal[end_date]']").value = "2026-09-14"
    JS
    click_button "Propose" # a submit button outside the form, wired via form=

    assert_text "Your dates were proposed"
    assert_equal 1, trip.date_proposals.count
  end

  test "the author can promote a member to guide from the preplan page" do
    alice = users(:alice)
    trip = alice.vacations.create!(name: "Someday", status: :preplan)
    trip.memberships.create!(user: users(:bob), role: :tourist, status: :accepted)
    sign_in_as alice

    visit vacation_path(trip)
    # Per-member actions live behind the roster's kebab menu.
    within("aside") { find("button[aria-label='Actions for #{users(:bob).display_name}']").click }
    within("dialog[open]") { click_button "Promote to guide" }
    assert_text "is now a guide"
  end
end
