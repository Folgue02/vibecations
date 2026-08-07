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

  test "shows the account and profile pages" do
    sign_in @alice
    get account_settings_path
    assert_response :success
    get profile_settings_path
    assert_response :success
  end

  test "the profile page requires authentication" do
    get profile_settings_path
    assert_redirected_to new_user_session_path
  end

  test "updates the nickname on the profile page" do
    sign_in @alice
    patch profile_settings_path, params: { user: { nickname: "Ali" } }
    assert_redirected_to profile_settings_path
    assert_equal "Ali", @alice.reload.nickname
  end

  test "updates the incoming friend request preference" do
    sign_in @alice
    assert @alice.accepts_friend_requests?

    patch account_settings_path, params: { user: { accepts_friend_requests: "0" } }

    assert_redirected_to account_settings_path
    assert_not @alice.reload.accepts_friend_requests?
  end

  test "updates the bio and travel vibes on the profile page" do
    sign_in @alice
    # The checkbox helper submits a leading blank; it should be stripped.
    patch profile_settings_path, params: { user: { bio: "Sun seeker", preferences: [ "", "relaxing", "foodie" ] } }
    assert_redirected_to profile_settings_path
    @alice.reload
    assert_equal "Sun seeker", @alice.bio
    assert_equal [ "relaxing", "foodie" ], @alice.preferences
  end

  test "unchecking every vibe clears them" do
    sign_in @alice
    @alice.update!(preferences: [ "relaxing" ])
    patch profile_settings_path, params: { user: { preferences: [ "" ] } } # nothing checked
    assert_empty @alice.reload.preferences
  end

  test "rejects an unknown vibe tag" do
    sign_in @alice
    patch profile_settings_path, params: { user: { preferences: [ "relaxing", "spelunking" ] } }
    assert_response :unprocessable_entity
    assert_empty @alice.reload.preferences
  end

  test "the account page only changes privacy, not profile fields" do
    sign_in @alice
    patch account_settings_path, params: { user: { nickname: "Hacker", bio: "x", accepts_friend_requests: "0" } }
    @alice.reload
    assert_not_equal "Hacker", @alice.nickname # nickname is a profile field now
    assert_not @alice.accepts_friend_requests?
  end
end
