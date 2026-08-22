require "test_helper"

class SystemMessageTest < ActiveSupport::TestCase
  include Rails.application.routes.url_helpers
  include ActionCable::TestHelper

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

  test "a subject is appended as a marker and referenced, without notifying" do
    stay = @beach.stays.create!(name: "Seaside Villa", start_date: @beach.start_date,
                                end_date: @beach.start_date + 2)

    assert_no_difference -> { Notification.count } do
      msg = SystemMessage.post(@beach, @alice, "added the stay", subject: stay)

      assert_equal "added the stay $[stay:#{stay.id}]", msg.body
      ref = msg.message_references.sole
      assert_equal stay, ref.referenceable
    end
  end

  test "an event subject uses the event sigil" do
    event = events(:snorkeling)
    msg = SystemMessage.post(@beach, @alice, "approved the activity", subject: event)
    assert_equal "approved the activity #[event:#{event.id}]", msg.body
    assert_equal event, msg.message_references.sole.referenceable
  end

  test "a subject the marker vocabulary can't link is dropped, and the line still posts" do
    # A User would notify them of a "mention"; an unsaved record has no id.
    unsaved = @beach.stays.new(name: "Nowhere")

    [ @bob, unsaved, Object.new ].each do |subject|
      msg = SystemMessage.post(@beach, @alice, "did a thing", subject:)
      assert_equal "did a thing", msg.body
      assert_empty msg.message_references
    end
    assert_equal 0, Notification.count
  end

  test "the subject's reference exists by the time the line is broadcast" do
    stay = @beach.stays.create!(name: "Seaside Villa", start_date: @beach.start_date,
                                end_date: @beach.start_date + 2)
    stream = Turbo::StreamsChannel.send(:stream_name_from, @beach.general_conversation)
    SystemMessage.post(@beach, @alice, "added the stay", subject: stay)

    # The broadcast renders in after_create_commit; if the reference were written
    # after create! returned, this copy would carry a broken chip while a reload
    # looked fine.
    payload = broadcasts(stream).last.to_s
    assert_includes payload, stay_path(stay)
    assert_includes payload, "Seaside Villa"
    assert_not_includes payload, "mention-broken"
  end

  test "post is a no-op without an actor or text" do
    assert_no_difference -> { Message.count } do
      SystemMessage.post(@beach, nil, "x")
      SystemMessage.post(@beach, @alice, "")
    end
  end
end
