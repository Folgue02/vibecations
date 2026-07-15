require "test_helper"

class FriendshipTest < ActiveSupport::TestCase
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
  end

  test "defaults to pending" do
    friendship = Friendship.new(user: @alice, friend: @bob)
    assert friendship.pending?
  end

  test "a user cannot befriend themselves" do
    friendship = Friendship.new(user: @alice, friend: @alice)
    assert_not friendship.valid?
    assert_includes friendship.errors[:friend], "can't be yourself"
  end

  test "the same directed request cannot be created twice" do
    Friendship.create!(user: @alice, friend: @bob)
    duplicate = Friendship.new(user: @alice, friend: @bob)
    assert_not duplicate.valid?
    assert_includes duplicate.errors[:user_id], "has already been taken"
  end
end
