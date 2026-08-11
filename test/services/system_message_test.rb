require "test_helper"

class SystemMessageTest < ActiveSupport::TestCase
  setup do
    @beach = vacations(:beach)
    @alice = users(:alice)
    @bob = users(:bob)
  end

  test "posts a flagged, mention-free line into the general channel" do
    assert_difference -> { @beach.general_conversation.messages.count }, 1 do
      SystemMessage.post(@beach, @alice, "added the stay “Villa”")
    end

    msg = @beach.general_conversation.messages.order(:id).last
    assert msg.system?
    assert_equal @alice, msg.user
    assert_equal "added the stay “Villa”", msg.body
    assert_empty msg.message_references, "system lines are stored verbatim, not mention-parsed"
    assert_empty msg.notifications
  end

  test "system lines never count toward a channel's unread total" do
    convo = @beach.general_conversation
    SystemMessage.post(@beach, @alice, "started the trip")
    assert_nil ConversationRead.unread_counts(@bob, [ convo.id ])[convo.id]
  end

  test "a real message from someone else still counts as unread" do
    convo = @beach.general_conversation
    convo.messages.create!(user: @alice, body: "hi team")
    assert_equal 1, ConversationRead.unread_counts(@bob, [ convo.id ])[convo.id]
  end

  test "post is a no-op without an actor or text" do
    assert_no_difference -> { Message.count } do
      SystemMessage.post(@beach, nil, "x")
      SystemMessage.post(@beach, @alice, "")
    end
  end
end
