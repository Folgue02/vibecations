require "application_system_test_case"

# People merged Friends and Messages. The rules worth guarding are the ones that
# made the merge worth doing: a row is a person, tapping one starts talking, and
# nothing about friend codes is allowed back onto the first screen.
class PeopleTest < ApplicationSystemTestCase
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
    @alice.update!(nickname: "Alice")
    @bob.update!(nickname: "Bobby")
    sign_in_as @alice
  end

  def befriend(other)
    Friendship.create!(user: @alice, friend: other, status: :accepted)
  end

  test "with nobody, the page is about adding somebody" do
    visit people_path
    assert_text "Add your first friend"
    assert_selector "input[name=code]"
    assert_text @alice.friend_code
  end

  test "one list: people you're talking to first, then everyone else by name" do
    befriend(@bob)
    befriend(@carol)
    older = Conversation.find_or_create_direct(@alice, @carol)
    older.messages.create!(user: @carol, body: "older one")
    newer = Conversation.find_or_create_direct(@alice, @bob)
    newer.messages.create!(user: @bob, body: "newer one")

    visit people_path
    # One list — nobody appears twice, however much you have said to them.
    assert_equal 2, all(".person-row").size

    names = all(".person-name").map(&:text)
    assert_equal [ "Bobby", @carol.display_name ], names,
                 "the most recent conversation should lead"
  end

  test "someone you have never messaged shows their code instead of a preview" do
    befriend(@bob)
    visit people_path
    assert_selector ".person-sub", text: @bob.friend_code
    assert_no_selector ".person-when"
  end

  test "the friend code is a footer, not the first thing you see" do
    befriend(@bob)
    visit people_path

    tops = page.evaluate_script(<<~JS)
      [document.querySelector(".person-row").getBoundingClientRect().top,
       document.querySelector(".people-code").getBoundingClientRect().top]
    JS
    assert_operator tops[0], :<, tops[1],
                    "a friend should appear above the friend code, not below it"
  end

  test "a friend's own actions live behind the row's menu" do
    befriend(@bob)
    visit people_path

    assert_no_link "View profile" # hidden until asked for
    first(".person-more").click
    assert_link "View profile", visible: true
    assert_button "Remove friend", visible: true
  end

  test "everything waiting is one line pointing at the Inbox" do
    befriend(@bob)
    trip = Vacation.create!(name: "Berlin in winter", author: @bob, status: :planning,
                            start_date: Date.current + 30, end_date: Date.current + 35)
    trip.memberships.create!(user: @alice, role: :tourist, status: :pending, invited_by: @bob)

    visit people_path
    assert_text "1 thing waiting — a trip invitation"
    click_link "Inbox"
    assert_selector "h1", text: "Inbox"
    assert_text "Berlin in winter"
  end

  test "the Add sheet carries both halves of the friend code" do
    befriend(@bob)
    visit people_path
    click_link "Add"
    assert_selector "dialog[open]"
    within("dialog[open]") do
      assert_selector "input[name=code]"
      assert_text @alice.friend_code
    end
  end

  test "search filters by name and by code, never by what someone said" do
    6.times { |i| befriend(User.create!(email: "p#{i}@example.com", password: "password123", nickname: "Person #{i}")) }
    befriend(@bob)
    convo = Conversation.find_or_create_direct(@alice, @bob)
    convo.messages.create!(user: @bob, body: "zebra crossing")

    visit people_path
    assert_selector ".person-row", minimum: 7

    fill_in "Search people", with: "Person 3"
    assert_selector ".person-row", count: 1

    # A code is how you find someone whose name you can't spell.
    fill_in "Search people", with: @bob.friend_code
    assert_selector ".person-row", text: "Bobby", count: 1

    # A preview is not a name — matching it makes the filter feel random.
    fill_in "Search people", with: "zebra"
    assert_no_selector ".person-row", visible: true
    assert_text "Nobody by that name."
  end

  test "search stays away until the list is long enough to need it" do
    befriend(@bob)
    visit people_path
    assert_no_selector "input[name=q]"
    assert_text "Tap anyone to talk to them."
  end

  test "the friend code stays on screen while the list scrolls" do
    12.times { |i| befriend(User.create!(email: "q#{i}@example.com", password: "password123", nickname: "Q#{i}")) }
    visit people_path
    page.execute_script("window.scrollTo(0, document.body.scrollHeight)")
    sleep 0.3
    assert_selector ".people-code", visible: true
    assert_button "Copy"
  end

  test "an empty Inbox says what would appear there" do
    visit inbox_path
    assert_text "Nothing waiting"
    assert_text "Trip invitations"
    assert_text "Friend requests"
    assert_text "Mentions"
  end
end
