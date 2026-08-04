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

  test "start a DM from the Friends page and send a message" do
    visit friendships_path
    within "li", text: "Bobby" do
      click_button "Message"
    end

    assert_selector "h1", text: "Bobby"
    fill_in "message[body]", with: "Hey Bobby!"
    click_button "Send"
    assert_selector "#messages", text: "Hey Bobby!"
    assert_equal "Hey Bobby!", Conversation.direct.last.messages.last.body
  end

  test "the Messages icon badges unread DMs and clears when read" do
    dm = Conversation.find_or_create_direct(@alice, @bob)
    dm.messages.create!(user: @bob, body: "psst")

    visit friendships_path # anywhere with the navbar
    assert_selector "a[title='Messages'] .notif-dot", text: "1"

    visit conversation_path(dm) # opening it marks read
    visit friendships_path
    assert_no_selector "a[title='Messages'] .notif-dot"
  end

  test "the inbox lists direct conversations" do
    Conversation.find_or_create_direct(@alice, @bob)
    visit conversations_path
    assert_selector "h1", text: "Messages"
    assert_text "Bobby"
  end
end
