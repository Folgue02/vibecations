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

  test "the show page includes a lifecycle-phases explainer" do
    sign_in @bob
    get vacation_path(@beach)
    assert_response :success
    assert_select "dialog h3", text: "Trip phases"
    assert_match "No dates yet", response.body # the Idea phase blurb
    assert_match "read-only", response.body    # the Finished phase blurb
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

  # ---- Lifecycle transitions --------------------------------------------

  test "author starts the trip once the start date has arrived" do
    @beach.update!(start_date: Date.current, end_date: nil, status: :planning)
    sign_in @alice
    patch start_vacation_path(@beach)
    assert @beach.reload.on_course?
  end

  test "starting the trip logs a system line in the general channel" do
    @beach.update!(start_date: Date.current, end_date: nil, status: :planning)
    sign_in @alice
    assert_difference -> { @beach.general_conversation.messages.where(system: true).count }, 1 do
      patch start_vacation_path(@beach)
    end
    assert_equal "started the trip", @beach.general_conversation.messages.where(system: true).order(:id).last.body
  end

  test "the author can start the trip early, before its start date" do
    @beach.update!(start_date: Date.current + 5, end_date: nil, status: :planning)
    sign_in @alice
    patch start_vacation_path(@beach)
    assert @beach.reload.on_course?, "early starts are allowed"
  end

  test "a plain tourist cannot transition the trip" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    @beach.update!(start_date: Date.current, end_date: nil, status: :planning)
    sign_in @carol
    patch start_vacation_path(@beach)
    assert_response :forbidden
    assert @beach.reload.planning?
  end

  test "author can finish the trip early, before its end date" do
    @beach.update!(start_date: Date.current - 5, end_date: Date.current + 1, status: :on_course)
    sign_in @alice
    patch finish_vacation_path(@beach)
    assert @beach.reload.finished?, "early finishes are allowed"
  end

  test "author can revert an on-course trip back to planning" do
    @beach.update!(status: :on_course)
    sign_in @alice
    patch revert_to_planning_vacation_path(@beach)
    assert @beach.reload.planning?
  end

  test "a finished trip locks content editing" do
    @beach.update!(status: :finished)
    sign_in @alice
    assert_no_difference -> { Event.count } do
      post vacation_events_path(@beach), params: { event: { name: "Late plan" } }
    end
    assert_response :forbidden
  end

  test "author reopens a finished trip back to on course" do
    @beach.update!(status: :finished)
    sign_in @alice
    patch reopen_vacation_path(@beach)
    assert @beach.reload.on_course?
  end

  test "reopen is rejected unless the trip is finished" do
    @beach.update!(status: :on_course)
    sign_in @alice
    patch reopen_vacation_path(@beach)
    assert @beach.reload.on_course? # unchanged, not reopened from a non-finished state
  end

  test "a finished trip ignores date-range edits but allows other changes" do
    @beach.update!(status: :finished, start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 8))
    sign_in @alice
    patch vacation_path(@beach), params: {
      vacation: { name: "Renamed", start_date: "2027-01-01", end_date: "2027-01-10" }
    }
    @beach.reload
    assert_equal "Renamed", @beach.name
    assert_equal Date.new(2026, 8, 1), @beach.start_date, "dates stay locked while finished"
    assert_equal Date.new(2026, 8, 8), @beach.end_date
  end

  test "after reopening, the dates can be changed again" do
    @beach.update!(status: :finished, start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 8))
    sign_in @alice
    patch reopen_vacation_path(@beach)
    patch vacation_path(@beach), params: { vacation: { end_date: "2026-08-10" } }
    assert_equal Date.new(2026, 8, 10), @beach.reload.end_date
  end

  test "the summary tab appears only for finished trips" do
    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-tab-name=?]", "summary", false

    @beach.update!(status: :finished)
    get vacation_path(@beach)
    assert_select "[data-tab-name=?]", "summary"
  end

  test "the now tab appears only for on-course trips" do
    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-tab-name=?]", "now", false

    @beach.update!(status: :on_course)
    get vacation_path(@beach)
    assert_select "[data-tab-name=?]", "now"
  end
end
