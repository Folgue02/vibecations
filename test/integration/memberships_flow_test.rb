require "test_helper"

class MembershipsFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)   # author of @beach
    @bob = users(:bob)       # guide of @beach
    @carol = users(:carol)
    @beach = vacations(:beach)
  end

  test "inviting a friend creates a pending invitation, not an instant member" do
    Friendship.create!(user: @alice, friend: @carol, status: :accepted)
    sign_in @alice

    assert_difference -> { @beach.memberships.pending.count }, 1 do
      post vacation_memberships_path(@beach), params: { user_id: @carol.id, role: "tourist" }
    end
    assert_not_includes @beach.reload.members, @carol
    assert @beach.memberships.find_by(user: @carol).pending?
  end

  test "you can't invite a non-friend" do
    sign_in @alice # alice and carol are not friends
    assert_no_difference -> { Membership.count } do
      post vacation_memberships_path(@beach), params: { user_id: @carol.id }
    end
    assert_redirected_to vacation_path(@beach) # no referrer: the Home fallback
  end

  test "a non-participant cannot invite" do
    sign_in @carol
    post vacation_memberships_path(@beach), params: { user_id: @bob.id }
    assert_response :forbidden
  end

  test "you cannot invite once the trip is finished" do
    Friendship.create!(user: @alice, friend: @carol, status: :accepted)
    @beach.update!(status: :finished)
    sign_in @alice
    assert_no_difference -> { Membership.count } do
      post vacation_memberships_path(@beach), params: { user_id: @carol.id, role: "tourist" }
    end
    assert_response :forbidden
  end

  test "a guide can invite a tourist but not a guide" do
    Friendship.create!(user: @bob, friend: @carol, status: :accepted)
    sign_in @bob # bob is a guide of @beach

    assert_difference -> { @beach.memberships.count }, 1 do
      post vacation_memberships_path(@beach), params: { user_id: @carol.id, role: "tourist" }
    end

    Membership.where(vacation: @beach, user: @carol).delete_all
    assert_no_difference -> { Membership.count } do
      post vacation_memberships_path(@beach), params: { user_id: @carol.id, role: "guide" }
    end
    assert_response :forbidden
  end

  test "the invitee accepts and becomes a member" do
    invite = @beach.memberships.create!(user: @carol, role: :tourist, status: :pending, invited_by: @alice)
    sign_in @carol
    patch accept_membership_path(invite)
    assert invite.reload.accepted?
    assert_includes @beach.reload.members, @carol
  end

  test "the invitee declines and no membership remains" do
    invite = @beach.memberships.create!(user: @carol, role: :tourist, status: :pending, invited_by: @alice)
    sign_in @carol
    assert_difference -> { Membership.count }, -1 do
      patch reject_membership_path(invite)
    end
  end

  test "only the invitee can accept their invitation" do
    invite = @beach.memberships.create!(user: @carol, role: :tourist, status: :pending, invited_by: @alice)
    sign_in @bob
    patch accept_membership_path(invite)
    assert_response :forbidden
    assert invite.reload.pending?
  end

  test "the author can promote a member to guide" do
    membership = @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in @alice
    patch membership_path(membership), params: { membership: { role: "guide" } }
    assert membership.reload.guide?
  end

  test "a non-author cannot change roles" do
    membership = @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in @bob # guide, not author
    patch membership_path(membership), params: { membership: { role: "guide" } }
    assert_response :forbidden
    assert membership.reload.tourist?
  end

  test "the author can remove a member" do
    sign_in @alice
    assert_difference -> { Membership.count }, -1 do
      delete membership_path(memberships(:bob_in_beach))
    end
    assert_redirected_to vacation_path(@beach) # no referrer: the Home fallback
  end
end
