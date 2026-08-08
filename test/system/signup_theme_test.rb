require "application_system_test_case"

class SignupThemeTest < ApplicationSystemTestCase
  # Force headless Chrome to report a colour-scheme preference, the way an OS
  # dark/light setting would, so we can exercise the prefers-theme controller.
  def emulate_color_scheme(value)
    page.driver.browser.execute_cdp(
      "Emulation.setEmulatedMedia",
      features: [ { name: "prefers-color-scheme", value: value } ]
    )
  end

  def complete_sign_up(email)
    fill_in "Email", with: email
    fill_in "Password", with: "password123"
    fill_in "Confirm password", with: "password123"
    click_button "Sign up"
    # Wait for the redirect after a successful sign-up before reading the DB, so
    # we don't race the POST that creates the account.
    assert_text "signed up successfully"
  end

  test "a dark-mode browser creates an account with the dark theme" do
    visit new_user_registration_path
    emulate_color_scheme("dark")
    visit new_user_registration_path # reload so the controller reads dark on connect

    complete_sign_up("darkfan@example.com")
    assert_equal "dark", User.find_by(email: "darkfan@example.com").theme
  end

  test "a light-mode browser creates an account with the light theme" do
    visit new_user_registration_path
    emulate_color_scheme("light")
    visit new_user_registration_path

    complete_sign_up("lightfan@example.com")
    assert_equal "light", User.find_by(email: "lightfan@example.com").theme
  end
end
