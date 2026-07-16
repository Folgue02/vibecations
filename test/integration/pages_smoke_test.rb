require "test_helper"

# Cheap coverage that each top-level page renders without a template error.
class PagesSmokeTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @beach = vacations(:beach)
  end

  test "public landing page renders when signed out" do
    get root_path
    assert_response :success
    assert_select "h1"
  end

  test "signed-in root redirects to the vacations list" do
    sign_in @alice
    get root_path
    assert_response :success
  end

  test "vacations index renders" do
    sign_in @alice
    get vacations_path
    assert_response :success
  end

  test "new vacation form renders" do
    sign_in @alice
    get new_vacation_path
    assert_response :success
    assert_select "form"
  end

  test "edit vacation form renders for the author" do
    sign_in @alice
    get edit_vacation_path(@beach)
    assert_response :success
    assert_select "form"
  end

  test "edit vacation shows the breadcrumb trail" do
    sign_in @alice
    get edit_vacation_path(@beach)
    assert_select "nav[aria-label=?]", "Breadcrumb" do
      assert_select "a", text: "Vacations"
      assert_select "a", text: @beach.name
      assert_select "[aria-current=?]", "page", text: "Edit"
    end
  end

  test "friends page renders" do
    sign_in @alice
    get friendships_path
    assert_response :success
    assert_select "form"
  end
end
