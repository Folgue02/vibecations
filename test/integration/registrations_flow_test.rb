require "test_helper"

class RegistrationsFlowTest < ActionDispatch::IntegrationTest
  def sign_up_params(theme: nil)
    user = { email: "newbie@example.com", password: "password123", password_confirmation: "password123" }
    user[:theme] = theme if theme
    { user: user }
  end

  test "a new account defaults to the light theme" do
    assert_difference -> { User.count }, 1 do
      post user_registration_path, params: sign_up_params
    end
    assert_equal "light", User.order(:created_at).last.theme
  end

  test "sign-up honours a dark theme sent by the browser preference" do
    assert_difference -> { User.count }, 1 do
      post user_registration_path, params: sign_up_params(theme: "dark")
    end
    assert_equal "dark", User.order(:created_at).last.theme
  end

  test "an invalid theme is rejected rather than silently defaulted" do
    assert_no_difference -> { User.count } do
      post user_registration_path, params: sign_up_params(theme: "not-a-theme")
    end
  end
end
