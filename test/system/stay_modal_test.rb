require "application_system_test_case"

# The new/edit stay forms open as a Turbo modal (desktop) / bottom-sheet (mobile)
# over the trip page; saving closes the modal and refreshes the list in place.
class StayModalTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach)
    sign_in_as users(:alice) # author → manager
  end

  # Native date inputs ignore keystroked ISO values in headless Chrome; set them
  # via JS instead (as date_range_bounds_test does).
  def set_value(selector, value)
    page.execute_script(<<~JS, selector, value)
      const el = document.querySelector(arguments[0])
      el.value = arguments[1]
      el.dispatchEvent(new Event("input", { bubbles: true }))
    JS
  end

  test "adding a stay via the modal closes it and refreshes the list" do
    visit vacation_path(@beach)
    click_button "Stays"
    click_link "Add stay"
    assert_selector "dialog[open]"

    fill_in "Name", with: "Hotel Roma"
    set_value "input[name='stay[start_date]']", "2026-08-01"
    set_value "input[name='stay[end_date]']", "2026-08-03"
    within("dialog[open]") { find("button[type=submit]").click }

    assert_no_selector "dialog[open]"
    assert_text "Hotel Roma"
  end

  test "editing a stay via the modal refreshes the card" do
    stay = @beach.stays.create!(name: "Seaside Villa",
                                start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 3))
    visit vacation_path(@beach)
    click_button "Stays"
    within("##{dom_id(stay)}") { click_link "Edit" }

    within "dialog[open]" do
      fill_in "Name", with: "Seaside Villa Deluxe"
      find("button[type=submit]").click
    end

    assert_no_selector "dialog[open]"
    assert_text "Seaside Villa Deluxe"
  end
end
