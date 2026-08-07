require "test_helper"

class UserProfileTest < ActiveSupport::TestCase
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
  end

  test "bio is capped and preferences must be known vibe tags" do
    @alice.bio = "a" * 301
    assert_not @alice.valid?

    @alice.bio = "Loves the sea"
    @alice.preferences = [ "relaxing", "nope" ]
    assert_not @alice.valid?
    assert @alice.errors[:preferences].any?

    @alice.preferences = [ "relaxing", "foodie" ]
    assert @alice.valid?
  end

  test "preferences round-trip as an array and expose labels" do
    @alice.update!(preferences: [ "relaxing", "exotic" ])
    assert_equal [ "relaxing", "exotic" ], @alice.reload.preferences
    assert_includes @alice.preference_labels, "🌴 Relaxing"
  end

  test "shared vacations are the trips both take part in" do
    beach = vacations(:beach) # alice author, bob accepted guide
    assert_includes @alice.shared_vacations_with(@bob), beach
    assert_equal @alice.shared_vacations_with(@bob).to_a,
                 @bob.shared_vacations_with(@alice).to_a
  end

  test "days together counts finished + on-course shared trips, not planning ones" do
    beach = vacations(:beach)
    beach.update!(status: :planning, start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 8))
    assert_equal 0, @alice.days_together_with(@bob), "planning trips don't count yet"

    beach.update!(status: :finished)
    assert_equal 8, @alice.days_together_with(@bob) # Aug 1..8 inclusive
  end

  test "common friends is the intersection of friend sets" do
    # carol befriends both alice and bob → a common friend
    carol = users(:carol)
    Friendship.create!(user: @alice, friend: carol, status: :accepted)
    Friendship.create!(user: @bob, friend: carol, status: :accepted)
    assert_includes @alice.common_friends_with(@bob), carol
  end
end
