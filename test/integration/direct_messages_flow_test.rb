require "test_helper"

class DirectMessagesFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)   # shares the beach trip with alice
    @carol = users(:carol) # stranger to alice
  end

  test "starting a DM with a trip-mate opens the conversation" do
    sign_in @alice
    assert_difference -> { Conversation.direct.count }, 1 do
      post direct_conversations_path, params: { with_user_id: @bob.id }
    end
    convo = Conversation.direct.last
    assert_redirected_to conversation_path(convo)

    # opening it again reuses the same conversation
    assert_no_difference -> { Conversation.direct.count } do
      post direct_conversations_path, params: { with_user_id: @bob.id }
    end
  end

  test "cannot DM someone you neither befriend nor share a trip with" do
    sign_in @alice
    assert_no_difference -> { Conversation.count } do
      post direct_conversations_path, params: { with_user_id: @carol.id }
    end
    assert_redirected_to people_path
  end

  test "only the two members can view a DM" do
    convo = Conversation.find_or_create_direct(@alice, @bob)
    sign_in @carol
    get conversation_path(convo)
    assert_response :forbidden

    sign_in @bob
    get conversation_path(convo)
    assert_response :success
  end

  test "a locked DM offers a friend-request button that sends the request and returns" do
    friendship = Friendship.create!(user: @alice, friend: @carol, status: :accepted)
    convo = Conversation.find_or_create_direct(@alice, @carol)
    friendship.destroy # now strangers → DM locked, no friendship row
    sign_in @alice

    get conversation_path(convo)
    assert_select "form[action=?]", friendships_path # the "send friend request" button

    assert_difference -> { Friendship.count }, 1 do
      post friendships_path, params: { code: @carol.friend_code },
           headers: { "Referer" => conversation_path(convo) }
    end
    assert_redirected_to conversation_path(convo)
    assert @carol.received_friendships.pending.exists?(user: @alice)
  end

  test "members post to a DM, but not once it is locked" do
    friendship = Friendship.create!(user: @alice, friend: @carol, status: :accepted)
    convo = Conversation.find_or_create_direct(@alice, @carol)
    sign_in @alice
    assert_difference -> { Message.count }, 1 do
      post conversation_messages_path(convo), params: { message: { body: "hi carol" } }
    end

    friendship.destroy # now neither friends nor trip-mates → locked
    assert_no_difference -> { Message.count } do
      post conversation_messages_path(convo), params: { message: { body: "still there?" } }
    end
    assert_response :forbidden
  end

  test "the inbox lists the user's direct conversations" do
    Conversation.find_or_create_direct(@alice, @bob)
    sign_in @alice
    get people_path
    assert_response :success
    assert_match @bob.display_name, response.body
  end

  test "People previews the last message, prefixed with You: for your own" do
    convo = Conversation.find_or_create_direct(@alice, @bob)
    convo.messages.create!(user: @bob, body: "you around?")
    convo.messages.create!(user: @alice, body: "yep, what's up?")
    sign_in @alice
    get people_path
    # The preview is a span inside the row link, not a paragraph — a row is one
    # tap target, so nothing inside it is a block of its own.
    assert_select ".person-sub", /You:\s*yep, what's up\?/
  end
end
