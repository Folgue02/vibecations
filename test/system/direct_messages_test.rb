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

  test "starting a DM from a friend row and sending a message" do
    visit friends_path
    first(".person-more").click
    click_button "Message"

    assert_selector "h1", text: "Bobby"
    fill_in "message[body]", with: "Hey Bobby!"
    click_button "Send"
    assert_selector "#messages", text: "Hey Bobby!"
    assert_equal "Hey Bobby!", Conversation.direct.last.messages.last.body
  end

  # The unread count rides on Chats — the only one of the two screens that can
  # be waiting on you.
  test "the Chats link badges unread DMs and clears when read" do
    dm = Conversation.find_or_create_direct(@alice, @bob)
    dm.messages.create!(user: @bob, body: "psst")

    visit chats_path # anywhere with the navbar
    assert_selector "a[title='Chats'] .nav-count", text: "1"

    visit conversation_path(dm) # opening it marks read
    visit chats_path
    assert_no_selector "a[title='Chats'] .nav-count"
  end

  test "Chats lists the conversation, and Friends lists the person" do
    Conversation.find_or_create_direct(@alice, @bob).messages.create!(user: @bob, body: "hi")

    visit chats_path
    assert_selector "h1", text: "Chats"
    assert_selector ".person-row", text: "Bobby", count: 1

    visit friends_path
    assert_selector "h1", text: "Friends"
    assert_selector ".person-row", text: "Bobby", count: 1
  end
end
