require "test_helper"

class ReactionTest < ActiveSupport::TestCase
  setup do
    @vacation = vacations(:beach)
    @event = @vacation.events.create!(name: "Museum")
    @stay = @vacation.stays.create!(name: "Hotel", start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 3))
    @user = users(:alice)
  end

  test "a reaction must belong to its reactable's own catalog" do
    assert @event.reactions.build(user: @user, reaction: "fun").valid?
    assert_not @event.reactions.build(user: @user, reaction: "cozy").valid?, "a stay key is invalid on an event"

    assert @stay.reactions.build(user: @user, reaction: "cozy").valid?
    assert_not @stay.reactions.build(user: @user, reaction: "fun").valid?, "an event key is invalid on a stay"
  end

  test "a user holds at most one reaction per reactable" do
    @event.reactions.create!(user: @user, reaction: "fun")
    second = @event.reactions.build(user: @user, reaction: "beautiful")
    assert_not second.valid?, "a second reaction from the same user on the same item is rejected"
  end

  test "the same user can react to both an event and a stay independently" do
    @event.reactions.create!(user: @user, reaction: "fun")
    stay_reaction = @stay.reactions.build(user: @user, reaction: "cozy")
    assert stay_reaction.valid?, "reactions are scoped per reactable, so a stay reaction is allowed"
  end

  test "each type partitions its own catalog by polarity" do
    assert_includes Event.reaction_keys_for(:positive), "fun"
    assert_includes Event.reaction_keys_for(:negative), "boring"

    assert_includes Stay.reaction_keys_for(:positive), "cozy"
    assert_includes Stay.reaction_keys_for(:negative), "dirty"
    assert_not_includes Stay.reaction_keys_for(:positive), "dirty"
  end
end
