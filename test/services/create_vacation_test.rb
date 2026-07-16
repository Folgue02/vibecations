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

  test "invites only real friends (as pending tourists)" do
    Friendship.create!(user: @alice, friend: @bob, status: :accepted)

    vacation = CreateVacation.call(
      author: @alice,
      attributes: { name: "Roadtrip", start_date: Date.new(2026, 7, 1) },
      member_ids: [ @bob.id, @carol.id ] # carol is not a friend
    )

    invitations = vacation.memberships.to_a
    assert_equal [ @bob ], invitations.map(&:user)
    assert invitations.all? { |m| m.pending? && m.tourist? }
    assert_empty vacation.members # not members until accepted
  end

  test "returns an unsaved vacation with errors when invalid" do
    assert_no_difference -> { Vacation.count } do
      vacation = CreateVacation.call(author: @alice, attributes: { name: "" })
      assert_not vacation.persisted?
      assert vacation.errors.present?
    end
  end
end
