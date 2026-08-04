require "test_helper"

class UserTest < ActiveSupport::TestCase
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
  end

  test "friends are mutual once a request is accepted, regardless of direction" do
    Friendship.create!(user: @alice, friend: @bob, status: :accepted)

    assert_includes @alice.friends, @bob
    assert_includes @bob.friends, @alice
  end

  test "pending and rejected requests do not count as friends" do
    Friendship.create!(user: @alice, friend: @bob, status: :pending)
    Friendship.create!(user: @alice, friend: @carol, status: :rejected)

    assert_empty @alice.friends
    assert_not @alice.friends_with?(@bob)
  end

  test "pending_received_requests only includes requests awaiting this user" do
    incoming = Friendship.create!(user: @bob, friend: @alice, status: :pending)
    Friendship.create!(user: @alice, friend: @carol, status: :pending)

    assert_equal [ incoming ], @alice.pending_received_requests.to_a
  end

  test "a unique 5-digit friend code is generated on creation" do
    user = User.create!(email: "newbie@example.com", password: "password123")
    assert_match(/\A\d{5}\z/, user.friend_code)
    assert_not_equal @alice.friend_code, user.friend_code
  end

  test "display_name uses the nickname, falling back to email" do
    assert_equal "Alice A.", @alice.display_name # alice has a nickname
    assert_equal @bob.email, @bob.display_name    # bob has none
  end

  test "theme must be one of the allowed themes" do
    @alice.theme = "neon"
    assert_not @alice.valid?
    assert_includes @alice.errors[:theme], "is not included in the list"
  end

  test "friendship_with finds the record in either direction" do
    friendship = Friendship.create!(user: @bob, friend: @alice, status: :pending)

    assert_equal friendship, @alice.friendship_with(@bob)
    assert_equal friendship, @bob.friendship_with(@alice)
  end

  test "unread_direct_count totals unread DM messages from other people" do
    dm = Conversation.find_or_create_direct(@alice, @bob)
    dm.messages.create!(user: @bob, body: "hey")
    dm.messages.create!(user: @bob, body: "you around?")
    dm.messages.create!(user: @alice, body: "here!") # own messages never count

    assert_equal 2, @alice.unread_direct_count # bob's two messages
    assert_equal 1, @bob.unread_direct_count   # alice's reply

    ConversationRead.mark_read(@alice, dm, dm.messages.maximum(:id))
    assert_equal 0, @alice.unread_direct_count
  end
end
