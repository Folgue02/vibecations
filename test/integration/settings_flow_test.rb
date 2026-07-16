require "test_helper"

class SettingsFlowTest < ActionDispatch::IntegrationTest
  setup { @alice = users(:alice) }

  test "requires authentication" do
    get settings_path
    assert_redirected_to new_user_session_path
  end

  test "shows the settings page" do
    sign_in @alice
    get settings_path
    assert_response :success
  end

  test "updates the theme" do
    sign_in @alice
    patch settings_path, params: { user: { theme: "tropical" } }
    assert_redirected_to settings_path
    assert_equal "tropical", @alice.reload.theme
  end

  test "rejects an invalid theme" do
    sign_in @alice
    patch settings_path, params: { user: { theme: "neon" } }
    assert_response :unprocessable_entity
    assert_equal "light", @alice.reload.theme
  end
end
