require "application_system_test_case"

# Chats and Friends are separate screens again. What matters is that the split
# doesn't bring back the flaws that caused the merge: a conversation list you
# can't start a conversation from, and two screens that are each mostly empty.
class ChatsAndFriendsTest < ApplicationSystemTestCase
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
    @alice.update!(nickname: "Alice")
    @bob.update!(nickname: "Bobby")
    sign_in_as @alice
  end

  def befriend(other)
    Friendship.create!(user: @alice, friend: other, status: :accepted)
  end

  # ---- Chats --------------------------------------------------------------

  test "an empty Chats page offers the way to start one" do
    visit chats_path
    assert_text "No conversations yet"
    click_link "New conversation"
    assert_selector "dialog[open]"
    assert_text "Nobody to message yet"
  end

  test "starting a conversation from the picker, which is why the split is safe" do
    befriend(@bob)
    visit chats_path
    click_link "New conversation"

    within("dialog[open]") { find(".person-row", text: "Bobby").click }
    # The thread page titles itself with the other person's name.
    assert_selector "h1, .font-display", text: "Bobby", wait: 5
    assert_equal 1, @alice.direct_conversations.count
  end

  test "the picker offers trip companions you never added, with the trip named" do
    trip = vacations(:beach)
    trip.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    trip.memberships.create!(user: @alice, role: :tourist, status: :accepted)

    visit new_chat_path
    assert_text "ON YOUR TRIPS" # the label is capitalised by CSS
    within(".app-card", text: @carol.display_name) { assert_text trip.name }
  end

  test "a conversation with a non-friend says so, and names the trip" do
    trip = vacations(:beach)
    trip.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    trip.memberships.create!(user: @alice, role: :tourist, status: :accepted)
    convo = Conversation.find_or_create_direct(@alice, @carol)
    convo.messages.create!(user: @carol, body: "about the hostel")

    visit chats_path
    assert_selector ".chat-stranger", text: /Not a friend/i
    assert_selector ".chat-stranger", text: /#{trip.name}/i

    # A friend's row carries no such label.
    befriend(@bob)
    Conversation.find_or_create_direct(@alice, @bob).messages.create!(user: @bob, body: "hi")
    visit chats_path
    assert_selector ".chat-stranger", count: 1
  end

  test "Chats never shows the roster" do
    befriend(@bob) # a friend with no conversation
    visit chats_path
    assert_no_text "Bobby"
    assert_text "No conversations yet"
  end

  # ---- Friends ------------------------------------------------------------

  test "with nobody, the add-by-code card is the whole screen" do
    visit friends_path
    assert_text "Add your first friend"
    assert_selector "input[name=code]"
    assert_text @alice.friend_code
    assert_button "Copy"
  end

  test "requests in flight are one Waiting group, both directions" do
    Friendship.create!(user: @carol, friend: @alice, status: :pending) # received
    Friendship.create!(user: @alice, friend: @bob, status: :pending)   # sent

    visit friends_path
    assert_selector "h2", text: /Waiting/i
    assert_button "Accept"          # received: answerable here
    assert_text "you asked"          # sent: informational, so nobody asks twice
    assert_text "Sent"
  end

  test "a friend row says when you have never messaged them" do
    befriend(@bob)
    visit friends_path
    assert_text "never messaged"

    Conversation.find_or_create_direct(@alice, @bob).messages.create!(user: @bob, body: "hi")
    visit friends_path
    assert_no_text "never messaged"
  end

  test "messaging from a friend row is the one crossing to Chats" do
    befriend(@bob)
    visit friends_path
    first(".person-more").click
    click_button "Message"
    assert_selector "h1", text: "Bobby"
  end

  # One card, two zones — their code in, yours out. They are two halves of one
  # errand, and splitting them across two cards was the mistake this replaces.
  test "the code card holds both halves, on any size of roster" do
    [ 1, 8 ].each do |count|
      Friendship.where(user: @alice).destroy_all
      count.times { |i| befriend(User.create!(email: "n#{count}#{i}@example.com", password: "password123", nickname: "N#{i}")) }

      visit friends_path
      within(".code-card") do
        assert_selector "input[name=code]"                 # theirs, to send
        assert_selector ".code-value", text: @alice.friend_code # yours, to be found by
        assert_button "Copy"
        assert_no_button "Share" # no such functionality in the app
      end
    end
  end

  test "search matches names and codes once the roster is long enough" do
    6.times { |i| befriend(User.create!(email: "p#{i}@example.com", password: "password123", nickname: "Person #{i}")) }
    visit friends_path
    fill_in "Search name or code", with: "Person 3"
    assert_selector ".person-row-wrap:not([hidden])", count: 1
  end

  test "a direct message has no breadcrumbs — its own header says where you are" do
    befriend(@bob)
    convo = Conversation.find_or_create_direct(@alice, @bob)
    visit conversation_path(convo)
    assert_no_selector "nav[aria-label=Breadcrumb]"
    assert_text "Bobby" # the thread header names them, and carries Back
    assert_link "Back"
  end

  test "Friends sits with the Inbox and badges pending requests" do
    Friendship.create!(user: @carol, friend: @alice, status: :pending)
    visit chats_path
    assert_selector "a[title='Friends'] .notif-dot", text: "1"
    find("a[title='Friends']").click
    assert_selector "h1", text: "Friends"
  end

  test "search stays away while the roster is short" do
    befriend(@bob)
    visit friends_path
    assert_no_selector "input[name=q]"
  end
end
