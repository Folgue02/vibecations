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

  test "sending a friend request creates a pending friendship" do
    sign_in @alice
    assert_difference -> { Friendship.count }, 1 do
      post friendships_path, params: { friendship: { email: @carol.email } }
    end
    assert_redirected_to friendships_path
    assert @alice.friendship_with(@carol).pending?
  end

  test "sending a request to an unknown email fails gracefully" do
    sign_in @alice
    assert_no_difference -> { Friendship.count } do
      post friendships_path, params: { friendship: { email: "nobody@example.com" } }
    end
    assert_redirected_to friendships_path
    follow_redirect!
    assert_match "No user found", response.body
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
