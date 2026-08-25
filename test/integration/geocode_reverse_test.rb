require "test_helper"

class GeocodeReverseTest < ActionDispatch::IntegrationTest
  test "reverse geocoding answers what is at a point, for signed-in readers only" do
    get geocode_at_path(lat: 38.7127, lng: -9.1393)
    assert_redirected_to new_user_session_path

    sign_in users(:alice)
    get geocode_at_path(lat: 38.7127, lng: -9.1393)
    assert_response :success
    assert_match(/stubbed/, JSON.parse(response.body)["label"])
  end

  test "a point with nothing to say is an empty answer, not an error" do
    sign_in users(:alice)
    get geocode_at_path(lat: "", lng: "")

    # The middle of a field or the sea has no nearest street, and that is a
    # normal answer — the picker simply offers no name.
    assert_response :success
    assert_equal({}, JSON.parse(response.body))
  end
end
