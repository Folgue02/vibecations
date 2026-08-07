require "application_system_test_case"

class ProfilesTest < ApplicationSystemTestCase
  test "clicking a member opens their profile" do
    beach = vacations(:beach) # alice author, bob accepted guide
    users(:bob).update!(nickname: "Bob", bio: "Sea lover")
    sign_in_as users(:alice)
    visit vacation_path(beach)

    find("a[href='#{user_path(users(:bob))}']", match: :first).click
    assert_selector "h1", text: "Bob"
    assert_text "Sea lover"
  end

  test "a friend can unfriend from the profile and stays on it" do
    Friendship.create!(user: users(:alice), friend: users(:bob), status: :accepted)
    users(:bob).update!(nickname: "Bob")
    sign_in_as users(:alice)
    visit user_path(users(:bob))

    accept_confirm { find("button", text: "Friends").click }
    assert_text "Friendship removed"          # redirect_back keeps us on the profile
    assert_button "Add friend"                # state flipped
    assert_not users(:alice).friends_with?(users(:bob))
  end

  test "a non-friend can add the person from their profile" do
    sign_in_as users(:carol)
    visit user_path(users(:bob))
    assert_button "Add friend"
    click_button "Add friend"
    assert_text "Friend request sent" # wait for the redirect_back + flash
    assert Friendship.exists?(user: users(:carol), friend: users(:bob))
  end
end
