require "test_helper"

class VacationSettingsFlowTest < ActionDispatch::IntegrationTest
  setup do
    @beach = vacations(:beach) # author alice, guide bob
    @alice = users(:alice)
    @bob = users(:bob)
    @carol = users(:carol)
  end

  test "the author can open and update trip settings" do
    sign_in @alice
    get edit_vacation_settings_path(@beach)
    assert_response :success

    patch vacation_settings_path(@beach), params: { vacation: {
      allow_suggestions: "0", reactions_enabled: "0", anonymous_pledges: "1",
      lock_itinerary_when_started: "1"
    } }
    assert_redirected_to vacation_path(@beach)
    @beach.reload
    assert_not @beach.allow_suggestions?
    assert_not @beach.reactions_enabled?
    assert @beach.anonymous_pledges?
    assert @beach.lock_itinerary_when_started?
  end

  test "a guide cannot edit trip settings (author-only)" do
    sign_in @bob
    get edit_vacation_settings_path(@beach)
    assert_response :forbidden
    patch vacation_settings_path(@beach), params: { vacation: { reactions_enabled: "0" } }
    assert_response :forbidden
  end

  test "with suggestions disabled a tourist cannot add content" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    @beach.update!(allow_suggestions: false)
    sign_in @carol
    get new_vacation_event_path(@beach)
    assert_response :forbidden
  end

  test "with reactions disabled the react endpoint is refused" do
    event = @beach.events.create!(name: "Snorkel", kind: :activity)
    @beach.update!(reactions_enabled: false)
    sign_in @bob
    post react_event_path(event), params: { reaction: "fun" }
    assert_response :forbidden
  end

  test "locking finances on-course blocks pledging" do
    @beach.update!(status: :on_course, lock_finances_when_started: true)
    sign_in @bob
    post vacation_pledges_path(@beach), params: { pledge: { amount: "50" } }
    assert_response :forbidden
  end

  test "when finances are locked your pledge renders read-only, not editable" do
    @beach.pledges.create!(user: @bob, amount: 90)
    @beach.update!(status: :on_course, lock_finances_when_started: true)
    sign_in @bob
    get vacation_path(@beach)
    assert_response :success
    assert_select "#your-pledge", false  # the edit form is gone
    assert_select "#pledge-entry", false # ...and its input
    assert_match "$90.00", response.body  # but your pledge is still shown
  end

  test "not locking finances leaves pledging open on-course" do
    @beach.update!(status: :on_course, lock_finances_when_started: false)
    sign_in @bob
    assert_difference -> { @beach.pledges.count }, 1 do
      post vacation_pledges_path(@beach), params: { pledge: { amount: "50" } }
    end
  end

  test "locking the itinerary on-course blocks adding content" do
    @beach.update!(status: :on_course, lock_itinerary_when_started: true)
    sign_in @bob # a guide would normally manage events
    get new_vacation_event_path(@beach)
    assert_response :forbidden
  end

  # ---- permission policies (slice 2) ----

  test "the author updates the permission settings" do
    sign_in @alice
    patch vacation_settings_path(@beach), params: { vacation: {
      invite_policy: "everyone", guides_manage_lifecycle: "0", guides_appoint_guides: "1"
    } }
    @beach.reload
    assert @beach.invite_everyone?
    assert_not @beach.guides_manage_lifecycle?
    assert @beach.guides_appoint_guides?
  end

  test "invite_policy gates who may send invitations" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in @carol

    # default (author + guides): a tourist can't invite
    post vacation_memberships_path(@beach), params: { user_id: 999_999, role: "tourist" }
    assert_response :forbidden

    # everyone: a tourist passes the policy gate (the friend check is separate)
    @beach.update!(invite_policy: :everyone)
    post vacation_memberships_path(@beach), params: { user_id: 999_999, role: "tourist" }
    assert_response :redirect
  end

  test "author_only invite policy blocks a guide" do
    @beach.update!(invite_policy: :author_only)
    sign_in @bob # guide
    post vacation_memberships_path(@beach), params: { user_id: 999_999, role: "tourist" }
    assert_response :forbidden
  end

  test "guides drive the lifecycle only when the setting allows it" do
    @beach.update!(status: :planning, guides_manage_lifecycle: false)
    sign_in @bob # guide
    patch start_vacation_path(@beach)
    assert_response :forbidden
    assert @beach.reload.planning?

    @beach.update!(guides_manage_lifecycle: true)
    patch start_vacation_path(@beach)
    assert @beach.reload.on_course?
  end

  test "guides appoint guides only when the setting allows it" do
    membership = @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in @bob # guide

    patch membership_path(membership), params: { membership: { role: "guide" } }
    assert_response :forbidden
    assert membership.reload.tourist?

    @beach.update!(guides_appoint_guides: true)
    patch membership_path(membership), params: { membership: { role: "guide" } }
    assert membership.reload.guide?
  end

  test "demotion stays author-only even when guides can appoint" do
    membership = @beach.memberships.create!(user: @carol, role: :guide, status: :accepted)
    @beach.update!(guides_appoint_guides: true)
    sign_in @bob # another guide
    patch membership_path(membership), params: { membership: { role: "tourist" } }
    assert_response :forbidden
    assert membership.reload.guide?
  end
end
