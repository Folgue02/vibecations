require "test_helper"

# A message used to refresh the whole trip page for everyone watching, to move a
# small number. Now each reader is sent only their own badges — and "their own"
# is the point: unread is not a property of the trip.
class ChatBadgesTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  setup do
    @beach = vacations(:beach)
    @general = @beach.general_conversation
  end

  test "each reader is sent their own count, and the sender is told nothing new" do
    @general.messages.create!(user: users(:alice), body: "morning")

    for_bob = ChatBadges.for(@beach).streams_for(users(:bob))
    for_alice = ChatBadges.for(@beach).streams_for(users(:alice))

    assert_includes for_bob, "chat-nav-badge"
    assert_match(/>1</, for_bob, "bob hasn't read alice's message")
    # Alice wrote it, so nothing of hers is unread: the badge renders empty.
    assert_includes for_alice, "chat-nav-badge"
    assert_no_match(/nav-count/, for_alice)
  end

  test "the total and the rows are always sent together, so they cannot disagree" do
    thread = @beach.conversations.create!(kind: :thread, title: "Food", created_by: users(:alice))
    @general.messages.create!(user: users(:alice), body: "one")
    thread.messages.create!(user: users(:alice), body: "two")

    streams = ChatBadges.for(@beach).streams_for(users(:bob))

    assert_includes streams, "unread_conversation_#{@general.id}"
    assert_includes streams, "unread_conversation_#{thread.id}"
    # One badge per conversation, plus the total — which is on screen twice, in
    # the desktop nav row and the phone's bottom bar.
    assert_equal 4, streams.scan(/nav-count/).size
    assert_equal 2, streams.scan(/>2</).size # both totals say two
  end

  test "a system log line moves no badge" do
    assert_no_enqueued_jobs(only: ChatBadgesJob) do
      @general.messages.create!(user: users(:alice), body: "added a stay", system: true)
    end
  end

  test "a direct message has no trip badges to move" do
    dm = Conversation.create!(kind: :direct)
    dm.conversation_participants.create!(user: users(:alice))
    dm.conversation_participants.create!(user: users(:bob))

    assert_no_enqueued_jobs(only: ChatBadgesJob) do
      dm.messages.create!(user: users(:alice), body: "hey")
    end
  end
end
