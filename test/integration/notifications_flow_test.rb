require "test_helper"

class NotificationsFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
    @beach = vacations(:beach)
  end

  test "requires authentication" do
    get notifications_path
    assert_redirected_to new_user_session_path
  end

  test "shows pending invitations and friend requests in tabs" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :pending, invited_by: @alice)
    Friendship.create!(user: @bob, friend: @carol, status: :pending)

    sign_in @carol
    get notifications_path
    assert_response :success
    assert_select "[data-tab-name=?]", "invitations"
    assert_select "[data-tab-name=?]", "friends"
    assert_match @beach.name, response.body
  end

  test "notification count sums invitations and friend requests" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :pending, invited_by: @alice)
    Friendship.create!(user: @bob, friend: @carol, status: :pending)

    assert_equal 2, @carol.pending_notifications_count
  end
end
