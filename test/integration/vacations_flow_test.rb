require "test_helper"

class VacationsFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
    @beach = vacations(:beach) # author: alice, member: bob
  end

  test "creating a vacation invites selected friends (pending)" do
    Friendship.create!(user: @alice, friend: @carol, status: :accepted)
    sign_in @alice

    assert_difference -> { Vacation.count }, 1 do
      post vacations_path, params: {
        vacation: {
          name: "City break", start_date: "2026-10-01",
          member_ids: [ @carol.id ]
        }
      }
    end

    vacation = Vacation.order(:created_at).last
    assert_redirected_to vacation
    invitation = vacation.memberships.find_by(user: @carol)
    assert invitation.pending?
    assert_not_includes vacation.members, @carol
  end

  test "creating a vacation ignores non-friend member ids" do
    sign_in @alice # alice and carol are not friends here
    post vacations_path, params: {
      vacation: { name: "Solo trip", start_date: "2026-10-01", member_ids: [ @carol.id ] }
    }
    vacation = Vacation.order(:created_at).last
    assert_not_includes vacation.members, @carol
  end

  test "invalid vacation re-renders the form" do
    sign_in @alice
    assert_no_difference -> { Vacation.count } do
      post vacations_path, params: { vacation: { name: "", start_date: "" } }
    end
    assert_response :unprocessable_entity
  end

  test "a member can view the vacation but not edit it" do
    sign_in @bob
    get vacation_path(@beach)
    assert_response :success

    get edit_vacation_path(@beach)
    assert_response :forbidden
  end

  test "a stranger cannot view the vacation" do
    sign_in @carol
    get vacation_path(@beach)
    assert_response :forbidden
  end

  test "the author can delete the vacation" do
    sign_in @alice
    assert_difference -> { Vacation.count }, -1 do
      delete vacation_path(@beach)
    end
    assert_redirected_to vacations_path
  end
end
