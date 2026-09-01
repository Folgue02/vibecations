require "test_helper"

class ChatFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
    @beach = vacations(:beach) # author: alice, member: bob; carol is a stranger
    @general = @beach.general_conversation
  end

  test "a participant can open a channel" do
    sign_in @bob
    get conversation_path(@general)
    assert_response :success
  end

  test "the channel loads only the most recent page" do
    (Message::PAGE_SIZE + 3).times { |i| @general.messages.create!(user: @alice, body: "m#{i}") }
    sign_in @bob
    get conversation_path(@general)
    assert_response :success
    assert_select "#messages [id^=message_]", count: Message::PAGE_SIZE
    assert_select "#load_older_trigger a" # "load earlier" is offered
  end

  test "load-earlier returns the older page as a turbo stream" do
    (Message::PAGE_SIZE + 3).times { |i| @general.messages.create!(user: @alice, body: "m#{i}") }
    cursor = @general.recent_messages.first
    sign_in @bob

    get conversation_messages_path(@general, before: cursor.id),
        headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :success
    assert_match "m0", response.body
    assert_match "turbo-stream", response.body
  end

  test "load-earlier is participant-only" do
    sign_in @carol
    get conversation_messages_path(@general, before: 1),
        headers: { "Accept" => "text/vnd.turbo-stream.html" }
    assert_response :forbidden
  end

  test "a non-participant cannot open a channel" do
    sign_in @carol
    get conversation_path(@general)
    assert_response :forbidden
  end

  test "a participant posts a message" do
    sign_in @bob
    assert_difference -> { @general.messages.count }, 1 do
      post conversation_messages_path(@general),
           params: { message: { body: "Hey team!" } }
    end
    assert_response :redirect # HTML fallback; the Turbo path is covered in system tests
  end

  test "a non-participant cannot post" do
    sign_in @carol
    assert_no_difference -> { Message.count } do
      post conversation_messages_path(@general),
           params: { message: { body: "sneaking in" } }
    end
    assert_response :forbidden
  end

  test "a blank message is rejected" do
    sign_in @bob
    assert_no_difference -> { Message.count } do
      post conversation_messages_path(@general),
           params: { message: { body: " " } }
    end
  end

  test "an @mention notifies the mentioned user and shows in their notification centre" do
    @alice.update!(nickname: "Alice")
    sign_in @bob
    post conversation_messages_path(@general), params: { message: { body: "hey @Alice" } }
    assert_equal 1, @alice.notifications.mention.unread.count

    sign_in @alice
    get inbox_path
    assert_response :success
    assert_select "h2", text: /Mentions/i
    # The row names who said it and where, then quotes them — "X mentioned you"
    # was a sentence about a thing rather than the thing.
    assert_select ".person-name", /#{@bob.display_name}/
    assert_select ".person-sub", /hey @Alice/
    # opening the centre clears the unread mentions
    assert_equal 0, @alice.notifications.mention.unread.count
  end

  test "opening a channel marks it read" do
    @general.messages.create!(user: @alice, body: "hi bob")
    assert_equal({ @general.id => 1 }, ConversationRead.unread_counts(@bob, [ @general.id ]))

    sign_in @bob
    get conversation_path(@general)
    assert_equal({}, ConversationRead.unread_counts(@bob, [ @general.id ]))
  end

  test "the read endpoint advances the pointer and is participant-only" do
    @general.messages.create!(user: @alice, body: "one")
    @general.messages.create!(user: @alice, body: "two")

    sign_in @carol
    post read_conversation_path(@general)
    assert_response :forbidden

    sign_in @bob
    assert_equal({ @general.id => 2 }, ConversationRead.unread_counts(@bob, [ @general.id ]))
    post read_conversation_path(@general)
    assert_response :success
    assert_equal({}, ConversationRead.unread_counts(@bob, [ @general.id ]))
    # The reply carries the reader's corrected badges, so the count for the
    # thread they are looking at clears without waiting for anything else.
    assert_match "chat-nav-badge", response.body
    assert_no_match(/nav-count/, response.body)
  end

  test "the Chat tab shows an unread badge for the general channel" do
    @general.messages.create!(user: @alice, body: "unread for bob")
    sign_in @bob
    get vacation_path(@beach)
    assert_select "[data-tab-name=?] .nav-count", "chat" # total badge on the Chat tab
  end

  test "the bell count includes unread mentions" do
    @alice.update!(nickname: "Alice")
    @general.messages.create!(user: @bob, body: "ping @Alice")
    assert_equal 1, @alice.pending_notifications_count
  end

  test "any participant can create a thread" do
    sign_in @bob # a guide, but any participant may create
    assert_difference -> { @beach.conversations.thread.count }, 1 do
      post vacation_conversations_path(@beach), params: { conversation: { title: "Restaurants" } }
    end
    thread = @beach.conversations.thread.last
    assert_equal @bob, thread.created_by
    assert_redirected_to conversation_path(thread)
  end

  test "a non-participant cannot create a thread" do
    sign_in @carol
    assert_no_difference -> { Conversation.count } do
      post vacation_conversations_path(@beach), params: { conversation: { title: "Nope" } }
    end
    assert_response :forbidden
  end

  test "a thread with a blank title is rejected" do
    sign_in @bob
    assert_no_difference -> { Conversation.count } do
      post vacation_conversations_path(@beach), params: { conversation: { title: "" } }
    end
    assert_redirected_to vacation_path(@beach, tab: "chat")
  end

  test "no new threads once the trip is finished" do
    @beach.update!(status: :finished)
    sign_in @bob
    assert_no_difference -> { Conversation.count } do
      post vacation_conversations_path(@beach), params: { conversation: { title: "Too late" } }
    end
    assert_redirected_to vacation_path(@beach, tab: "chat")
  end

  test "posting to a finished thread is locked, but the general channel stays open" do
    thread = @beach.conversations.create!(kind: :thread, title: "Food", created_by: @alice)
    @beach.update!(status: :finished)
    sign_in @bob

    assert_no_difference -> { Message.count } do
      post conversation_messages_path(thread), params: { message: { body: "late" } }
    end
    assert_response :forbidden

    assert_difference -> { Message.count }, 1 do
      post conversation_messages_path(@general), params: { message: { body: "still open" } }
    end
  end
  test "a mention of a deleted account still names them, muted and unlinked" do
    carol = users(:carol)
    carol.update!(nickname: "Carol C.")
    @beach.memberships.create!(user: carol, role: :tourist, status: :accepted)
    @beach.general_conversation.messages.create!(user: @bob, body: "welcome @Carol C.!")
    carol.destroy # the account goes; the message that named it stays

    sign_in @bob
    get conversation_path(@beach.general_conversation)
    assert_select ".mention.mention-broken", text: "@Carol C."
    assert_select "a.mention", count: 0
  end
end
