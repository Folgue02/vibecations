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
  # ---- Theme darkness ----------------------------------------------------

  test "every theme is classified light or dark, and the list matches the CSS" do
    css = Rails.root.join("app/assets/tailwind/application.css").read

    # Read each theme's own --bg-base rather than trusting the list: this is the
    # one thing that tells us whether a theme is dark, and it lives in the
    # stylesheet. Someone adding a theme without classifying it fails here.
    User::THEMES.each do |theme|
      block = css[/\[data-theme="#{theme}"\]\s*\{(.*?)\}/m, 1]
      assert block, "#{theme} has no [data-theme] block in the stylesheet"

      hex = block[/--bg-base:\s*#([0-9a-fA-F]{6})/, 1]
      assert hex, "#{theme} does not define --bg-base"

      r, g, b = hex.scan(/../).map { |pair| pair.to_i(16) }
      dark = ((0.299 * r) + (0.587 * g) + (0.114 * b)) < 128

      assert_equal dark, User::DARK_THEMES.include?(theme),
                   "#{theme}'s background is #{dark ? 'dark' : 'light'} (##{hex}), " \
                   "but User::DARK_THEMES says otherwise"
    end
  end

  test "the map's basemap follows the reader's theme" do
    assert users(:alice).becomes(User).tap { |u| u.theme = "deep_sea" }.dark_theme?
    assert_not users(:alice).becomes(User).tap { |u| u.theme = "sakura" }.dark_theme?
  end

  test "closing an account keeps the general costs it added to other people's trips" do
    beach = vacations(:beach)
    carol = users(:carol)
    beach.memberships.create!(user: carol, role: :tourist, status: :accepted)
    line = beach.cost_lines.create!(category: :misc, amount: 10, created_by: carol)

    # The money is the trip's, not hers: the line survives, unowned, and what the
    # trip costs everyone else does not move.
    assert_no_difference -> { beach.cost_lines.count } do
      carol.destroy!
    end
    assert_nil line.reload.created_by_id
    assert_equal 10, beach.reload.cost.to_i
  end
end
