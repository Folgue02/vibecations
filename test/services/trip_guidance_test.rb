require "test_helper"

# "What you can do" — the guidance block on trip Home. What's pinned here is the
# rule, not the wording: an item shows only on **capability × novelty**, the
# lists are **partitioned by role** rather than stacked, and they are capped at
# three. See TripGuidance.
class TripGuidanceTest < ActiveSupport::TestCase
  setup do
    @alice = users(:alice)  # author of beach
    @bob = users(:bob)      # guide on beach
    @carol = users(:carol)  # made a tourist below
    @vacation = vacations(:beach) # planning, Aug 1–8 2026, two events, no stays
    @vacation.memberships.create!(user: @carol, role: :tourist, status: :accepted,
                                  invited_by: @alice)
  end

  # ---- Partitioned by role ----------------------------------------------

  test "a tourist and an organiser are offered different things on the same trip" do
    tourist = keys_for(@carol)
    organiser = keys_for(@alice)

    assert_equal %i[suggest_stay react share_travel], tourist
    # No invite row: the trip already has three people on it.
    assert_equal %i[set_budget], organiser
    assert_empty tourist & organiser, "the two lists must be partitioned, not stacked"
  end

  test "someone who isn't on the trip is offered nothing" do
    outsider = User.create!(email: "dave@example.com", password: "password",
                            friend_code: "19999")
    assert_empty keys_for(outsider)
  end

  # ---- Novelty: an item leaves once you've done the thing ----------------

  test "sharing a travel leg retires the travel item" do
    assert_includes keys_for(@carol), :share_travel

    @vacation.travel_plans.create!(user: @carol, arrival_on: @vacation.start_date)
    assert_not_includes keys_for(@carol), :share_travel
  end

  test "one departure counts as sharing, exactly as Home counts it" do
    @vacation.travel_plans.create!(user: @carol, departure_on: @vacation.end_date)
    assert_not_includes keys_for(@carol), :share_travel
  end

  test "answering \"I'm already there\" retires the item too" do
    # The whole point of the state: without it this person has no date to give,
    # so they'd be asked to share an arrival for the rest of the trip.
    @vacation.travel_plans.create!(user: @carol, arrival_state: "not_travelling")
    assert_not_includes keys_for(@carol), :share_travel
  end

  test "reacting once retires the reaction item" do
    assert_includes keys_for(@carol), :react

    events(:snorkeling).reactions.create!(user: @carol, reaction: "fun")
    assert_not_includes keys_for(@carol), :react
  end

  test "adding a stay retires the suggest item" do
    assert_includes keys_for(@carol), :suggest_stay

    @vacation.stays.create!(name: "Hostel", created_by: @carol, suggested_by: @carol,
                            status: :suggested, start_date: @vacation.start_date,
                            end_date: @vacation.start_date + 1)
    assert_not_includes keys_for(@carol), :suggest_stay
  end

  test "setting a target retires the budget item" do
    assert_includes keys_for(@alice), :set_budget

    @vacation.update!(budget: 900)
    assert_not_includes keys_for(@alice), :set_budget
  end

  test "inviting anyone retires the invite item, pending or accepted" do
    Friendship.create!(user: @alice, friend: @bob, status: :accepted)
    only_me = Vacation.create!(name: "Solo", author: @alice, start_date: Date.current + 30)
    assert_includes keys_for(@alice, only_me), :invite

    only_me.memberships.create!(user: @bob, role: :tourist, status: :pending, invited_by: @alice)
    assert_not_includes keys_for(@alice, only_me), :invite
  end

  test "someone with no friends is not told to invite anyone" do
    # Invitations only go to friends, so this row would be one that no action of
    # theirs can clear — the wallpaper capability × novelty exists to prevent.
    only_me = Vacation.create!(name: "Solo", author: @alice, start_date: Date.current + 30)
    assert_empty @alice.friends
    assert_not_includes keys_for(@alice, only_me), :invite
  end

  # ---- Possible but pointless -------------------------------------------

  test "a fully covered trip stops asking for somewhere to stay" do
    @vacation.stays.create!(name: "Villa", start_date: @vacation.start_date,
                            end_date: @vacation.end_date, created_by: @alice)
    assert_not_includes keys_for(@carol), :suggest_stay
  end

  test "a trip with nothing to react to doesn't ask for a reaction" do
    @vacation.events.destroy_all
    assert_not_includes keys_for(@carol), :react
  end

  test "the suggest item counts the nights that have nowhere booked" do
    item = items_for(@carol).find { |i| i.key == :suggest_stay }
    assert_equal 7, item.count # Aug 1–8, seven nights, no stays
  end

  # ---- Capability: the trip's configuration, not just the role -----------

  test "reactions switched off removes the reaction item" do
    @vacation.update!(reactions_enabled: false)
    assert_not_includes keys_for(@carol), :react
  end

  test "suggestions switched off removes a tourist's suggest item but not a guide's reach" do
    @vacation.update!(allow_suggestions: false)
    assert_not_includes keys_for(@carol), :suggest_stay
    # The organiser's list never had it — partitioned, not stacked.
    assert_not_includes keys_for(@alice), :suggest_stay
  end

  test "locked finances on a running trip remove the budget item" do
    @vacation.update!(status: :on_course, lock_finances_when_started: true)
    assert_not_includes keys_for(@alice), :set_budget

    @vacation.update!(lock_finances_when_started: false)
    assert_includes keys_for(@alice), :set_budget
  end

  test "locked travel on a running trip removes the travel item" do
    @vacation.update!(status: :on_course, lock_travel_when_started: true)
    assert_not_includes keys_for(@carol), :share_travel
  end

  test "a running trip only offers reactions on things that haven't started" do
    @vacation.update!(start_date: Date.current - 1, end_date: Date.current + 5)
    events(:snorkeling).update!(starts_at: Time.current - 2.hours, ends_at: Time.current - 1.hour)
    events(:old_town).destroy
    @vacation.update!(status: :on_course)
    assert_not_includes keys_for(@carol), :react

    @vacation.events.create!(name: "Later", kind: :activity, starts_at: Time.current + 2.hours)
    assert_includes keys_for(@carol), :react
  end

  # ---- The cap ----------------------------------------------------------

  test "never more than three rows, in any phase or role" do
    idea = preplan_trip
    idea.visions.create!(proposed_by: @alice, body: "Somewhere warm")
    # A maximal list: preplan, a member, nothing done yet.
    assert_equal TripGuidance::MAX_ITEMS, items_for(@carol, idea).size

    [ [ @alice, idea ], [ @carol, idea ], [ @alice, @vacation ], [ @carol, @vacation ] ].each do |user, trip|
      assert_operator items_for(user, trip).size, :<=, TripGuidance::MAX_ITEMS
    end
  end

  # ---- Preplan ----------------------------------------------------------

  test "preplan offers a member the two questions and the chat" do
    idea = preplan_trip
    idea.visions.create!(proposed_by: @alice, body: "Somewhere warm")

    assert_equal %i[propose_dates vote_on_vision say_hello], keys_for(@carol, idea)
  end

  test "a field nobody has proposed anything for isn't a vote you're missing" do
    idea = preplan_trip
    assert_not_includes keys_for(@carol, idea), :vote_on_vision
  end

  test "voting on the vision retires that item" do
    idea = preplan_trip
    vision = idea.visions.create!(proposed_by: @alice, body: "Somewhere warm")
    vision.votes.create!(user: @carol, vacation: idea)

    assert_not_includes keys_for(@carol, idea), :vote_on_vision
  end

  test "having posted in the chat retires the hello" do
    idea = preplan_trip
    assert_includes keys_for(@carol, idea), :say_hello
    assert_not_includes keys_for(@carol, idea, chat_posted: true), :say_hello
  end

  test "preplan offers the organiser locking in, and only once everyone has voted" do
    idea = preplan_trip
    idea.visions.create!(proposed_by: @alice, body: "Somewhere warm")
    proposal = idea.date_proposals.create!(proposed_by: @alice, start_date: Date.current + 30,
                                           end_date: Date.current + 37)

    # Carol hasn't voted on the dates yet, so nothing is closable.
    assert_not_includes keys_for(@alice, idea), :lock_dates

    proposal.votes.create!(user: @alice, vacation: idea)
    proposal.votes.create!(user: @carol, vacation: idea)
    assert_includes keys_for(@alice, idea), :lock_dates
  end

  test "only the author may lock the dates in" do
    idea = preplan_trip
    idea.memberships.create!(user: @bob, role: :guide, status: :accepted, invited_by: @alice)
    proposal = idea.date_proposals.create!(proposed_by: @alice, start_date: Date.current + 30,
                                           end_date: Date.current + 37)
    [ @alice, @bob, @carol ].each { |u| proposal.votes.create!(user: u, vacation: idea) }

    assert_includes keys_for(@alice, idea), :lock_dates
    assert_not_includes keys_for(@bob, idea), :lock_dates
  end

  test "the organiser is asked to write the vision only while nobody has" do
    idea = preplan_trip
    assert_includes keys_for(@alice, idea), :write_vision

    idea.visions.create!(proposed_by: @carol, body: "Anywhere with a lake")
    assert_not_includes keys_for(@alice, idea), :write_vision
  end

  # ---- Finished ---------------------------------------------------------

  test "a finished trip offers nothing, because nothing may be added to one" do
    @vacation.update!(status: :finished)
    assert_empty keys_for(@alice)
    assert_empty keys_for(@carol)
    # The model is the reason, not taste: nothing on a finished trip is
    # editable, so no photo can be attached to a stay (see TripGuidance).
    stay = @vacation.stays.create!(name: "Villa", start_date: @vacation.start_date,
                                   end_date: @vacation.end_date, created_by: @alice)
    assert_not stay.editable_by?(@alice)
  end

  # ---- Dismissal --------------------------------------------------------

  test "dismissal is the person's, not the trip's — and doesn't erase the items" do
    guidance = guidance_for(@carol)
    assert_not guidance.dismissed?

    @carol.update!(hide_trip_tips: true)
    dismissed = guidance_for(@carol)
    assert dismissed.dismissed?
    # Still computed: the quiet "tips are hidden" line only has something to say
    # while it is hiding something.
    assert dismissed.any?
  end

  private

  # A dateless trip in the idea stage, with Carol on it.
  def preplan_trip
    idea = Vacation.create!(name: "Somewhere", author: @alice, status: :preplan)
    idea.memberships.create!(user: @carol, role: :tourist, status: :accepted, invited_by: @alice)
    idea
  end

  def keys_for(user, vacation = @vacation, **opts)
    items_for(user, vacation, **opts).map(&:key)
  end

  def items_for(user, vacation = @vacation, **opts)
    guidance_for(user, vacation, **opts).items
  end

  def guidance_for(user, vacation = @vacation, chat_posted: false)
    vacation.reload
    TripHome.new(vacation: vacation, user: user, warnings: VacationWarnings.new(vacation),
                 events: vacation.events.includes(:reactions).to_a,
                 stays: vacation.stays.includes(:reactions).to_a,
                 travel_plans: vacation.travel_plans.to_a,
                 date_proposals: vacation.date_proposals.includes(:votes).to_a,
                 visions: vacation.visions.includes(:votes).to_a,
                 participants: vacation.participants.to_a,
                 memberships: vacation.memberships.includes(:user).to_a,
                 chat_posted: chat_posted).guidance
  end
end
