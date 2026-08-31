require "test_helper"

class NotificationsFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
    @beach = vacations(:beach)
  end

  test "requires authentication" do
    get inbox_path
    assert_redirected_to new_user_session_path
  end

  # The tabs are gone: everything waiting is grouped in one scroll, and a group
  # with nothing in it is not rendered at all.
  test "shows pending invitations and friend requests as groups" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :pending, invited_by: @alice)
    Friendship.create!(user: @bob, friend: @carol, status: :pending)

    sign_in @carol
    get inbox_path
    assert_response :success
    assert_select "h2", text: /Trip invitations/i
    assert_select "h2", text: /Friend requests/i
    assert_match @beach.name, response.body
  end

  test "the mentions group appears once, and opening the inbox marks them read" do
    general = @beach.general_conversation
    2.times { |i| general.messages.create!(user: @alice, body: "ping @#{@bob.display_name} #{i}") }

    sign_in @bob
    get inbox_path
    assert_response :success
    assert_select "h2", text: /Mentions/i
    assert_equal 2, @bob.notifications.mention.count
    # Opening the inbox is reading it.
    assert_equal 0, @bob.notifications.mention.unread.count
  end

  test "notification count sums invitations and friend requests" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :pending, invited_by: @alice)
    Friendship.create!(user: @bob, friend: @carol, status: :pending)

    assert_equal 2, @carol.pending_notifications_count
  end
end
