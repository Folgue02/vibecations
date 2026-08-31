require "application_system_test_case"

class DirectMessagesTest < ApplicationSystemTestCase
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @alice.update!(nickname: "Alice")
    @bob.update!(nickname: "Bobby")
    Friendship.create!(user: @alice, friend: @bob, status: :accepted)
    sign_in_as @alice
  end

  # The row itself starts the conversation — that is the point of merging
  # Friends and Messages, and why a friend row has no buttons on it.
  test "tapping a friend on People starts a DM and sends a message" do
    visit people_path
    find(".person-row", text: "Bobby").click

    assert_selector "h1", text: "Bobby"
    fill_in "message[body]", with: "Hey Bobby!"
    click_button "Send"
    assert_selector "#messages", text: "Hey Bobby!"
    assert_equal "Hey Bobby!", Conversation.direct.last.messages.last.body
  end

  # One People entry now, carrying the unread count — a separate messages icon
  # opened the very same page.
  test "the People link badges unread DMs and clears when read" do
    dm = Conversation.find_or_create_direct(@alice, @bob)
    dm.messages.create!(user: @bob, body: "psst")

    visit people_path # anywhere with the navbar
    assert_selector "a[title='People'] .nav-count", text: "1"

    visit conversation_path(dm) # opening it marks read
    visit people_path
    assert_no_selector "a[title='People'] .nav-count"
  end

  # One list: a friend you have messaged is still one person, not two rows.
  test "People lists each person exactly once" do
    Conversation.find_or_create_direct(@alice, @bob)
    visit people_path
    assert_selector "h1", text: "People"
    assert_selector ".person-row", text: "Bobby", count: 1
  end
end
