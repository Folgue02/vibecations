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

  test "the mentions tab badges the unread count, captured before it clears" do
    general = @beach.general_conversation
    2.times { |i| general.messages.create!(user: @alice, body: "ping @#{@bob.display_name} #{i}") }

    sign_in @bob
    get notifications_path
    assert_response :success
    # Badge shows "2" the first time even though this very visit marks them read.
    assert_select "[data-tab-name='mentions'] .nav-count", text: "2"

    get notifications_path # already seen → no badge now
    assert_select "[data-tab-name='mentions'] .nav-count", false
  end

  test "notification count sums invitations and friend requests" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :pending, invited_by: @alice)
    Friendship.create!(user: @bob, friend: @carol, status: :pending)

    assert_equal 2, @carol.pending_notifications_count
  end
end
