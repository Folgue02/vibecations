require "application_system_test_case"

class ChatTest < ApplicationSystemTestCase
  setup do
    @bob = users(:bob) # accepted guide of the beach trip
    @beach = vacations(:beach)
    @general = @beach.general_conversation
    sign_in_as @bob
  end

  test "posting a message shows it live in the channel" do
    visit conversation_path(@general)
    assert_text "No messages yet"

    fill_in "message[body]", with: "Hello from the beach"
    click_button "Send"

    # Arrives via the Turbo Stream broadcast (async cable in test), no reload.
    assert_selector "#messages", text: "Hello from the beach"
    assert_no_text "No messages yet" # placeholder hides once a message follows it
    assert_equal "Hello from the beach", @general.messages.last.body
  end

  test "the Chat tab lists the General channel and opens it" do
    visit vacation_path(@beach)
    click_button "Chat"
    within "[data-tab-name='chat'][data-tabs-target='panel']" do
      click_link "General"
    end
    assert_selector "h1", text: "General"
  end

  test "a message seen live while viewing is marked read" do
    visit conversation_path(@general)

    # Alice posts while Bob is looking — it arrives via broadcast...
    @general.messages.create!(user: users(:alice), body: "seen it live")
    assert_selector "#messages", text: "seen it live"

    # ...and the read ping should clear Bob's unread for this channel.
    ok = false
    30.times do
      break ok = true if ConversationRead.unread_counts(@bob, [ @general.id ]).empty?
      sleep 0.1
    end
    assert ok, "a live-seen message should be marked read"
  end

  test "a conversation opens scrolled to the newest message" do
    30.times { |i| @general.messages.create!(user: @bob, body: "line #{i}") }
    visit conversation_path(@general)
    assert_text "line 29"

    at_bottom = page.evaluate_script(
      "(() => { const el = document.getElementById('messages'); " \
      "return el.scrollHeight - (el.scrollTop + el.clientHeight) < 5; })()"
    )
    assert at_bottom, "the message list should open scrolled to the bottom"
  end

  test "load earlier reveals older messages without a reload" do
    (Message::PAGE_SIZE + 2).times { |i| @general.messages.create!(user: @bob, body: "msg-#{i}") }

    visit conversation_path(@general)
    assert_no_text "msg-0"                       # paged out of the initial load
    assert_text "msg-#{Message::PAGE_SIZE + 1}"  # newest is shown

    click_link "Load earlier messages"
    assert_text "msg-0"                          # now revealed, no navigation
  end

  test "creating a thread from the Chat tab opens it" do
    visit vacation_path(@beach)
    click_button "Chat"
    within "[data-tab-name='chat'][data-tabs-target='panel']" do
      click_button "New thread"
    end
    within "dialog[open]" do
      fill_in "conversation[title]", with: "Restaurants to try"
      click_button "Create thread"
    end
    assert_selector "h1", text: "Restaurants to try"
  end
end
