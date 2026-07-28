require "test_helper"

class DirectConversationTest < ActiveSupport::TestCase
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
  end

  test "can_dm_with? requires friendship or a shared vacation" do
    assert_not @alice.can_dm_with?(@carol), "strangers can't DM"

    Friendship.create!(user: @alice, friend: @carol, status: :accepted)
    assert @alice.can_dm_with?(@carol), "friends can DM"

    # bob shares the beach trip with alice (author) though they aren't friends
    assert @alice.can_dm_with?(@bob), "trip-mates can DM"
    assert_not @alice.can_dm_with?(@alice), "not with yourself"
  end

  test "find_or_create_direct is idempotent per unordered pair" do
    a = Conversation.find_or_create_direct(@alice, @bob)
    b = Conversation.find_or_create_direct(@bob, @alice)
    assert a.direct?
    assert_equal a, b
    assert_equal [ @alice.id, @bob.id ].sort, a.direct_members.map(&:id).sort
  end

  test "participants and other_participant on a DM" do
    convo = Conversation.find_or_create_direct(@alice, @bob)
    assert convo.participant?(@alice)
    assert convo.participant?(@bob)
    assert_not convo.participant?(@carol)
    assert_equal @bob, convo.other_participant(@alice)
    assert_equal @alice, convo.other_participant(@bob)
  end

  test "a DM locks when the two can no longer message" do
    friendship = Friendship.create!(user: @alice, friend: @carol, status: :accepted)
    convo = Conversation.find_or_create_direct(@alice, @carol)
    assert_not convo.locked?, "open while friends"

    friendship.destroy # unfriend, and they share no trip
    assert convo.reload.locked?, "locked once neither friends nor trip-mates"
  end

  test "a DM stays open after unfriending if they still share a trip" do
    friendship = Friendship.create!(user: @alice, friend: @bob, status: :accepted)
    convo = Conversation.find_or_create_direct(@alice, @bob)
    friendship.destroy
    assert_not convo.reload.locked?, "still trip-mates on the beach vacation"
  end
end
