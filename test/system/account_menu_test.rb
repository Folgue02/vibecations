require "application_system_test_case"

class AccountMenuTest < ApplicationSystemTestCase
  setup { sign_in_as users(:alice) }

  test "the account menu opens on click and closes on an outside click" do
    visit vacations_path
    assert_no_selector "[data-menu-target='panel']", visible: true

    find("[data-controller='menu'] button[data-action='menu#toggle']").click
    assert_selector "[data-menu-target='panel']", visible: true, text: "Sign out"

    find("h1", text: "Your vacations").click # outside the menu, non-navigating
    assert_no_selector "[data-menu-target='panel']", visible: true
  end
end
