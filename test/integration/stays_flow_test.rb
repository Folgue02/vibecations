require "test_helper"

class StaysFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice) # author
    @bob = users(:bob)     # guide
    @carol = users(:carol)
    @beach = vacations(:beach)
  end

  test "a guide can add a stay" do
    sign_in @bob
    assert_difference -> { @beach.stays.count }, 1 do
      post vacation_stays_path(@beach), params: {
        stay: { name: "Seaside flat", start_date: "2026-08-01", end_date: "2026-08-04",
                price: "100", per_day: "1" }
      }
    end
    assert_redirected_to @beach
    assert_equal 300, @beach.stays.last.total_cost
  end

  test "a tourist cannot manage stays" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in @carol
    get new_vacation_stay_path(@beach)
    assert_response :forbidden
    assert_no_difference -> { @beach.stays.count } do
      post vacation_stays_path(@beach), params: { stay: { name: "X", start_date: "2026-08-01", end_date: "2026-08-02" } }
    end
    assert_response :forbidden
  end

  test "a guide can edit and remove a stay" do
    stay = @beach.stays.create!(name: "Hotel", start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 4))
    sign_in @bob
    get edit_stay_path(stay)
    assert_response :success

    patch stay_path(stay), params: { stay: { name: "Hostel" } }
    assert_equal "Hostel", stay.reload.name

    assert_difference -> { Stay.count }, -1 do
      delete stay_path(stay)
    end
  end
end
