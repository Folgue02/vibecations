require "test_helper"

class ConversationReadTest < ActiveSupport::TestCase
  setup do
    @beach = vacations(:beach) # alice author, bob member
    @alice = users(:alice)
    @bob = users(:bob)
    @general = @beach.general_conversation
  end

  test "unread counts only others' messages past the read pointer" do
    m1 = @general.messages.create!(user: @bob, body: "one")
    @general.messages.create!(user: @bob, body: "two")
    @general.messages.create!(user: @alice, body: "mine") # never counts against alice

    # alice has read nothing yet → 2 unread (bob's two)
    assert_equal({ @general.id => 2 }, ConversationRead.unread_counts(@alice, [ @general.id ]))

    # mark read up to bob's first → 1 unread left
    ConversationRead.mark_read(@alice, @general, m1.id)
    assert_equal({ @general.id => 1 }, ConversationRead.unread_counts(@alice, [ @general.id ]))
  end

  test "reading up to the latest clears the unread count" do
    @general.messages.create!(user: @bob, body: "hi")
    latest = @general.messages.create!(user: @bob, body: "you there?")
    ConversationRead.mark_read(@alice, @general, latest.id)
    assert_equal({}, ConversationRead.unread_counts(@alice, [ @general.id ]))
  end

  test "mark_read never moves the pointer backwards" do
    a = @general.messages.create!(user: @bob, body: "a")
    b = @general.messages.create!(user: @bob, body: "b")
    ConversationRead.mark_read(@alice, @general, b.id)
    ConversationRead.mark_read(@alice, @general, a.id) # older — ignored
    assert_equal b.id, ConversationRead.find_by(user: @alice, conversation: @general).last_read_message_id
  end

  test "your own messages never make a conversation unread for you" do
    @general.messages.create!(user: @alice, body: "just me")
    assert_equal({}, ConversationRead.unread_counts(@alice, [ @general.id ]))
  end
end
