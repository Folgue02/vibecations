require "test_helper"

class MessageTest < ActiveSupport::TestCase
  setup do
    @beach = vacations(:beach) # author alice, member bob
    @alice = users(:alice)
    @bob = users(:bob)
    @alice.update!(nickname: "Alice")
    @general = @beach.general_conversation
  end

  test "posting a mention stores a marker, a reference and a notification" do
    message = @general.messages.create!(user: @bob, body: "welcome @Alice!")

    assert_equal "welcome @[user:#{@alice.id}]!", message.body
    ref = message.message_references.sole
    assert_equal "User", ref.referenceable_type
    assert_equal @alice, ref.referenceable

    notification = Notification.sole
    assert notification.mention?
    assert_equal @alice, notification.recipient
    assert_equal message, notification.message
    assert notification.read_at.nil?
  end

  test "an explicit <@name!code> token resolves by friend code" do
    message = @general.messages.create!(user: @bob, body: "welcome <@Alice!#{@alice.friend_code}>!")

    assert_equal "welcome @[user:#{@alice.id}]!", message.body
    assert_equal @alice, message.message_references.sole.referenceable
    assert_equal @alice, Notification.sole.recipient
  end

  test "mentioning yourself records a reference but no notification" do
    assert_no_difference -> { Notification.count } do
      message = @general.messages.create!(user: @alice, body: "note to self @Alice")
      assert_equal 1, message.message_references.count
    end
  end

  test "a plain message creates no references or notifications" do
    assert_no_difference [ -> { MessageReference.count }, -> { Notification.count } ] do
      @general.messages.create!(user: @bob, body: "just chatting")
    end
  end

  test "mentioning a non-participant does nothing" do
    # carol isn't on this trip, so she can't be mentioned here
    assert_no_difference -> { Notification.count } do
      message = @general.messages.create!(user: @bob, body: "hi @#{users(:carol).email}")
      assert_empty message.message_references
    end
  end

  test "referencing an event or stay stores a marker and reference, no notification" do
    event = events(:snorkeling)
    stay = @beach.stays.create!(name: "Beach House", start_date: @beach.start_date, end_date: @beach.end_date)

    assert_no_difference -> { Notification.count } do
      message = @general.messages.create!(user: @bob, body: "book #Snorkeling near $Beach House")
      assert_equal "book #[event:#{event.id}] near $[stay:#{stay.id}]", message.body
      refs = message.message_references.index_by(&:referenceable_type)
      assert_equal event, refs["Event"].referenceable
      assert_equal stay, refs["Stay"].referenceable
    end
  end

  test "event and stay references are not resolved in a DM" do
    convo = Conversation.find_or_create_direct(@alice, @bob) # no vacation
    message = convo.messages.create!(user: @bob, body: "let's do #Snorkeling")
    assert_equal "let's do #Snorkeling", message.body # sigil left as plain text
    assert_empty message.message_references
  end
end
