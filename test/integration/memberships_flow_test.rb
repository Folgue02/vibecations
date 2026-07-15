require "test_helper"

class MembershipsFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
    @beach = vacations(:beach) # author: alice, member: bob
  end

  test "the author can add a friend as a member" do
    Friendship.create!(user: @alice, friend: @carol, status: :accepted)
    sign_in @alice
    assert_difference -> { @beach.members.count }, 1 do
      post vacation_memberships_path(@beach), params: { user_id: @carol.id }
    end
    assert_includes @beach.reload.members, @carol
  end

  test "the author cannot add a non-friend" do
    sign_in @alice # alice and carol are not friends
    assert_no_difference -> { @beach.members.count } do
      post vacation_memberships_path(@beach), params: { user_id: @carol.id }
    end
    assert_redirected_to @beach
  end

  test "a non-author cannot manage members" do
    sign_in @bob
    post vacation_memberships_path(@beach), params: { user_id: @carol.id }
    assert_response :forbidden
  end

  test "the author can remove a member" do
    membership = memberships(:bob_in_beach)
    sign_in @alice
    assert_difference -> { Membership.count }, -1 do
      delete membership_path(membership)
    end
    assert_redirected_to @beach
  end
end
