require "test_helper"

class ConversationTest < ActiveSupport::TestCase
  setup do
    @vacation = vacations(:beach) # author: alice, member: bob (guide)
  end

  test "only one general channel per vacation" do
    @vacation.conversations.create!(kind: :general)
    dup = @vacation.conversations.build(kind: :general)
    assert_not dup.valid?
  end

  test "threads require a title" do
    thread = @vacation.conversations.build(kind: :thread)
    assert_not thread.valid?
    assert_includes thread.errors[:title], "can't be blank"
  end

  test "general_conversation is found or created idempotently" do
    first = @vacation.general_conversation
    assert first.general?
    assert_equal first, @vacation.reload.general_conversation
    assert_equal 1, @vacation.conversations.general.count
  end

  test "display_title is General for the general channel, else the title" do
    assert_equal "General", @vacation.general_conversation.display_title
    thread = @vacation.conversations.create!(kind: :thread, title: "Food")
    assert_equal "Food", thread.display_title
  end

  test "threads lock when the trip is finished; general never does" do
    general = @vacation.general_conversation
    thread = @vacation.conversations.create!(kind: :thread, title: "Food")

    @vacation.update!(status: :finished)
    assert thread.reload.locked?
    assert_not general.reload.locked?
  end

  test "participant? tracks the vacation's participants" do
    convo = @vacation.general_conversation
    assert convo.participant?(users(:alice)) # author
    assert convo.participant?(users(:bob))   # accepted member
    assert_not convo.participant?(users(:carol))
    assert_not convo.participant?(nil)
  end
end
