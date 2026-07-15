require "test_helper"

class CreateVacationTest < ActiveSupport::TestCase
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
  end

  test "persists the vacation for the author" do
    vacation = CreateVacation.call(
      author: @alice,
      attributes: { name: "Roadtrip", start_date: Date.new(2026, 7, 1) }
    )

    assert vacation.persisted?
    assert_equal @alice, vacation.author
  end

  test "adds only real friends as members" do
    Friendship.create!(user: @alice, friend: @bob, status: :accepted)

    vacation = CreateVacation.call(
      author: @alice,
      attributes: { name: "Roadtrip", start_date: Date.new(2026, 7, 1) },
      member_ids: [ @bob.id, @carol.id ] # carol is not a friend
    )

    assert_equal [ @bob ], vacation.members.to_a
  end

  test "returns an unsaved vacation with errors when invalid" do
    assert_no_difference -> { Vacation.count } do
      vacation = CreateVacation.call(author: @alice, attributes: { name: "" })
      assert_not vacation.persisted?
      assert vacation.errors.present?
    end
  end
end
