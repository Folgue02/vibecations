require "test_helper"

class GeocodeControllerTest < ActionDispatch::IntegrationTest
  test "signed-in users get JSON suggestions" do
    sign_in users(:alice)
    get geocode_path(q: "Rome")
    assert_response :success
    assert_equal "application/json", response.media_type
    body = JSON.parse(response.body)
    assert body.first["label"].include?("Rome")
    assert body.first.key?("latitude")
    assert body.first.key?("longitude")
  end

  test "a query shorter than two characters returns an empty list" do
    sign_in users(:alice)
    get geocode_path(q: "R")
    assert_equal [], JSON.parse(response.body)
  end

  test "it requires authentication" do
    get geocode_path(q: "Rome")
    assert_redirected_to new_user_session_path
  end
end
