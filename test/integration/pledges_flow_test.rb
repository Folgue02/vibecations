require "test_helper"

class PledgesFlowTest < ActionDispatch::IntegrationTest
  setup do
    @beach = vacations(:beach) # author alice, guide bob
    @bob = users(:bob)
    @carol = users(:carol)
  end

  test "a participant creates, updates, then removes their pledge" do
    sign_in @bob
    assert_difference -> { @beach.pledges.count }, 1 do
      post vacation_pledges_path(@beach), params: { pledge: { amount: "120" } }
    end
    pledge = @beach.pledges.find_by(user: @bob)
    assert_equal 120, pledge.amount

    # A second create is an upsert on the same pledge, not a new row.
    assert_no_difference -> { @beach.pledges.count } do
      post vacation_pledges_path(@beach), params: { pledge: { amount: "200" } }
    end
    assert_equal 200, pledge.reload.amount

    patch pledge_path(pledge), params: { pledge: { amount: "80" } }
    assert_equal 80, pledge.reload.amount

    assert_difference -> { @beach.pledges.count }, -1 do
      delete pledge_path(pledge)
    end
  end

  test "a tourist can pledge too" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in @carol
    assert_difference -> { @beach.pledges.count }, 1 do
      post vacation_pledges_path(@beach), params: { pledge: { amount: "50" } }
    end
  end

  test "a member cannot edit someone else's pledge" do
    others = @beach.pledges.create!(user: @beach.author, amount: 100)
    sign_in @bob
    patch pledge_path(others), params: { pledge: { amount: "0" } }
    assert_response :forbidden
    assert_equal 100, others.reload.amount
  end

  test "pledging works during preplan" do
    @beach.update!(status: :preplan)
    sign_in @bob
    assert_difference -> { @beach.pledges.count }, 1 do
      post vacation_pledges_path(@beach), params: { pledge: { amount: "40" } }
    end
    assert_redirected_to vacation_path(@beach, anchor: "finances")
  end

  test "a non-participant cannot pledge" do
    sign_in @carol # not on this trip
    post vacation_pledges_path(@beach), params: { pledge: { amount: "50" } }
    assert_response :forbidden
  end

  test "no pledging once the trip is finished" do
    @beach.update!(status: :finished)
    sign_in @bob
    post vacation_pledges_path(@beach), params: { pledge: { amount: "50" } }
    assert_response :forbidden
  end
end
