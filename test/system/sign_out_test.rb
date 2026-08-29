require "application_system_test_case"
# Sign-out now hands back the browser's push subscription first (it belongs to
# the machine, not the session). If that ever blocks or throws, people cannot
# sign out — so the path is guarded here.
class SignOutTest < ApplicationSystemTestCase
  test "signing out is never blocked by the push hand-back" do
    sign_in_as users(:alice)
    visit vacations_path
    find("button[title='Account']").click
    sleep 0.3
    click_button "Sign out"
    sleep 1
    assert_current_path root_path
    assert_no_selector "button[title='Account']", wait: 5
  end
end
