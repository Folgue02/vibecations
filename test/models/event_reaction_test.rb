require "test_helper"

class EventReactionTest < ActiveSupport::TestCase
  setup do
    @vacation = vacations(:beach)
    @event = @vacation.events.create!(name: "Museum")
    @user = users(:alice)
  end

  test "requires a known reaction key" do
    reaction = @event.event_reactions.build(user: @user, reaction: "nope")
    assert_not reaction.valid?
    assert_includes reaction.errors[:reaction], "is not included in the list"
  end

  test "a user holds at most one reaction per event" do
    @event.event_reactions.create!(user: @user, reaction: "fun")
    second = @event.event_reactions.build(user: @user, reaction: "beautiful")
    assert_not second.valid?, "a second reaction from the same user is rejected"
  end

  test "keys_for partitions the catalog by polarity" do
    assert_includes EventReaction.keys_for(:positive), "fun"
    assert_includes EventReaction.keys_for(:negative), "boring"
    assert_not_includes EventReaction.keys_for(:positive), "boring"
  end
end
