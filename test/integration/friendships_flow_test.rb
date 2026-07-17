require "test_helper"

class FriendshipsFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
  end

  test "index requires authentication" do
    get friendships_path
    assert_redirected_to new_user_session_path
  end

  test "sending a friend request by code creates a pending friendship" do
    sign_in @alice
    assert_difference -> { Friendship.count }, 1 do
      post friendships_path, params: { code: @carol.friend_code }
    end
    assert_redirected_to friendships_path
    assert @alice.friendship_with(@carol).pending?
  end

  test "an unknown code fails gracefully" do
    sign_in @alice
    assert_no_difference -> { Friendship.count } do
      post friendships_path, params: { code: "00000" }
    end
    assert_redirected_to friendships_path
    follow_redirect!
    assert_match "No user found", response.body
  end

  test "you can't friend yourself with your own code" do
    sign_in @alice
    assert_no_difference -> { Friendship.count } do
      post friendships_path, params: { code: @alice.friend_code }
    end
    follow_redirect!
    assert_match "your own code", response.body
  end

  test "a request to a user who disabled requests is silently dropped" do
    @carol.update!(accepts_friend_requests: false)
    sign_in @alice

    assert_no_difference -> { Friendship.count } do
      post friendships_path, params: { code: @carol.friend_code }
    end

    # The sender sees the same success and is not told about the opt-out.
    assert_redirected_to friendships_path
    follow_redirect!
    assert_match "Friend request sent", response.body
  end

  test "the receiver can accept a request" do
    request = Friendship.create!(user: @bob, friend: @alice, status: :pending)
    sign_in @alice
    patch accept_friendship_path(request)
    assert request.reload.accepted?
  end

  test "a non-receiver cannot accept a request" do
    request = Friendship.create!(user: @bob, friend: @alice, status: :pending)
    sign_in @carol
    patch accept_friendship_path(request)
    assert_response :forbidden
    assert request.reload.pending?
  end

  test "the receiver can reject a request" do
    request = Friendship.create!(user: @bob, friend: @alice, status: :pending)
    sign_in @alice
    patch reject_friendship_path(request)
    assert request.reload.rejected?
  end
end
