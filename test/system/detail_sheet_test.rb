require "application_system_test_case"

# Event/stay detail opens as a Turbo modal (desktop) / bottom-sheet (mobile) over
# the trip page; Edit swaps the sheet's content for the form in place.
class DetailSheetTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach)
    @event = @beach.events.create!(name: "Colosseum", kind: :activity,
                                   starts_at: Time.zone.local(2026, 8, 2, 10))
    @stay = @beach.stays.create!(name: "Seaside Villa",
                                 start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 3))
  end

  test "an event card opens its detail in a sheet without leaving the trip page" do
    sign_in_as users(:alice)
    visit vacation_path(@beach)
    click_button "Events" # the trip page lands on Home
    within("##{dom_id(@event)}") { click_link "Colosseum" }

    assert_selector "dialog[open]"
    assert_equal 1, all("dialog[open]").size
    assert_selector ".trip-block", text: @beach.name # the trip shell is still underneath
    assert_current_path vacation_path(@beach, tab: "events")
  end

  test "editing from the event sheet swaps its content in place and saves" do
    sign_in_as users(:alice)
    visit vacation_path(@beach)
    click_button "Events" # the trip page lands on Home
    within("##{dom_id(@event)}") { click_link "Colosseum" }
    within("dialog[open]") { click_link "Edit" }

    assert_selector "dialog[open] input[name='event[name]']"
    assert_equal 1, all("dialog[open]").size # replaced, not stacked

    within("dialog[open]") do
      fill_in "Name", with: "Colosseum tour"
      find("button[type=submit]").click
    end

    assert_no_selector "dialog[open]"
    assert_text "Colosseum tour"
  end

  test "a stay card opens its detail in a sheet and edits in place" do
    sign_in_as users(:alice)
    visit vacation_path(@beach)
    click_button "Stays"
    within("##{dom_id(@stay)}") { click_link "Seaside Villa" }

    assert_selector "dialog[open]"
    within("dialog[open]") { click_link "Edit" }
    assert_selector "dialog[open] input[name='stay[name]']"
    assert_equal 1, all("dialog[open]").size

    within("dialog[open]") do
      fill_in "Name", with: "Seaside Suite"
      find("button[type=submit]").click
    end

    assert_no_selector "dialog[open]"
    assert_text "Seaside Suite"
  end

  test "a sparse event offers dashed shortcuts into its edit form" do
    sparse = @beach.events.create!(name: "Limoncello tasting", kind: :activity)
    sign_in_as users(:alice)
    visit vacation_path(@beach)
    click_button "Events" # the trip page lands on Home
    within("##{dom_id(sparse)}") { click_link "Limoncello tasting" }

    within "dialog[open] .form-sheet-body" do
      assert_selector ".chip-add", text: "Date"
      assert_selector ".chip-add", text: "Location"
      assert_selector ".chip-add", text: "Cost"
      assert_selector ".chip-add", text: "Notes"
    end
    # A chip is only a shortcut to the edit form we already have.
    find("dialog[open] .chip-add", text: "Location").click
    assert_selector "dialog[open] input[name='event[location]']"
  end

  test "only the missing facts get a shortcut chip" do
    sign_in_as users(:alice)
    visit vacation_path(@beach)
    click_button "Events" # the trip page lands on Home
    within("##{dom_id(@event)}") { click_link "Colosseum" }

    within "dialog[open] .form-sheet-body" do
      assert_no_selector ".chip-add", text: "Date" # it has a start time
      assert_selector ".chip-add", text: "Location"
    end
  end

  test "a tourist gets the sheet without editing affordances" do
    @beach.memberships.create!(user: users(:carol), role: :tourist, status: :accepted)
    sign_in_as users(:carol)
    visit vacation_path(@beach)
    click_button "Events" # the trip page lands on Home
    within("##{dom_id(@event)}") { click_link "Colosseum" }

    within "dialog[open]" do
      assert_no_link "Edit"
      assert_no_button "Remove"
      assert_no_selector ".chip-add" # nothing to add if you can't edit
    end
  end
end
