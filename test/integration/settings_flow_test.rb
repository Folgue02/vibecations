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
    assert_response :no_content
    assert_equal "tropical", @alice.reload.theme
  end

  test "rejects an invalid theme" do
    sign_in @alice
    patch settings_path, params: { user: { theme: "neon" } }
    assert_response :unprocessable_entity
    assert_equal "light", @alice.reload.theme
  end

  test "account page requires authentication" do
    get account_settings_path
    assert_redirected_to new_user_session_path
  end

  test "shows the account page" do
    sign_in @alice
    get account_settings_path
    assert_response :success
  end

  test "updates the nickname" do
    sign_in @alice
    patch account_settings_path, params: { user: { nickname: "Ali" } }
    assert_redirected_to account_settings_path
    assert_equal "Ali", @alice.reload.nickname
  end

  test "updates the incoming friend request preference" do
    sign_in @alice
    assert @alice.accepts_friend_requests?

    patch account_settings_path, params: { user: { accepts_friend_requests: "0" } }

    assert_redirected_to account_settings_path
    assert_not @alice.reload.accepts_friend_requests?
  end
end
