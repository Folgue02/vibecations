require "test_helper"

class ProfilesFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
  end

  test "a profile is reachable by friend code" do
    sign_in @alice
    get user_path(@bob) # to_param is the friend code
    assert_response :success
    assert_equal "/users/#{@bob.friend_code}", user_path(@bob)
  end

  test "email is never shown, even for a nickname-less user" do
    @bob.update!(nickname: nil) # display_name would fall back to the email
    Friendship.create!(user: @alice, friend: @bob, status: :accepted)
    sign_in @alice
    get user_path(@bob)
    assert_response :success
    assert_no_match(/#{Regexp.escape(@bob.email)}/, response.body)
  end

  test "a friend sees relationship stats, bio and vibe tags" do
    Friendship.create!(user: @alice, friend: @bob, status: :accepted)
    @bob.update!(bio: "Loves the sea", preferences: [ "relaxing" ])
    sign_in @alice
    get user_path(@bob)
    assert_match "days together", response.body       # relationship stats block
    assert_match "friends in common", response.body
    assert_match "Loves the sea", response.body
    assert_match "Relaxing", response.body
  end

  test "a non-friend sees bio and tags but no stats, and can add them" do
    @bob.update!(bio: "Peak bagger", preferences: [ "adventurous" ])
    sign_in @carol
    get user_path(@bob)
    assert_match "Peak bagger", response.body
    assert_no_match(/trips together/, response.body)
    assert_select "form[action=?]", friendships_path # the Add friend button
  end

  test "a friend's profile offers an unfriend action" do
    Friendship.create!(user: @alice, friend: @bob, status: :accepted)
    sign_in @alice
    get user_path(@bob)
    assert_select "form[action=?]", friendship_path(@alice.friendship_with(@bob)) do
      assert_select "input[name='_method'][value='delete']"
    end
  end

  test "a friend's profile has a message button; a non-friend's does not" do
    Friendship.create!(user: @alice, friend: @bob, status: :accepted)
    sign_in @alice
    get user_path(@bob)
    assert_select "form[action=?]", direct_conversations_path # Message button

    sign_in @carol # not a friend of bob
    get user_path(@bob)
    assert_select "form[action=?]", direct_conversations_path, count: 0
  end

  test "your own profile offers editing in profile settings" do
    sign_in @bob
    get user_path(@bob)
    assert_select "a[href=?]", profile_settings_path
  end

  test "an unknown friend code is not found" do
    sign_in @alice
    get "/users/00000"
    assert_response :not_found
  end
end
