require "test_helper"

class PreplanFlowTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
  end

  test "creating in preplan mode makes a dateless idea trip" do
    sign_in @alice
    assert_difference -> { Vacation.count }, 1 do
      post vacations_path, params: { mode: "preplan", vacation: { name: "Someday trip" } }
    end
    trip = Vacation.order(:created_at).last
    assert trip.preplan?
    assert_nil trip.start_date
    assert_redirected_to trip
  end

  test "the preplan page shows the decide sections, not the itinerary tabs" do
    trip = @alice.vacations.create!(name: "Idea", status: :preplan)
    sign_in @alice
    get vacation_path(trip)
    assert_response :success
    assert_select "[data-tabs-target='panel'][data-tab-name='dates']"
    assert_select "[data-tabs-target='panel'][data-tab-name='vision']"
    assert_select "[data-tab-name='events']", count: 0 # itinerary tabs are gated off
    assert_select "aside" # the members side panel is still there
  end

  test "content cannot be added while in preplan" do
    trip = @alice.vacations.create!(name: "Idea", status: :preplan)
    sign_in @alice
    assert_no_difference -> { Event.count } do
      post vacation_events_path(trip), params: { event: { name: "Thing", kind: "activity" } }
    end
    assert_response :forbidden
  end

  test "anyone proposes and votes; the author locks in and starts planning" do
    trip = @alice.vacations.create!(name: "Idea", status: :preplan)
    trip.memberships.create!(user: @bob, role: :tourist, status: :accepted)

    # A tourist may propose dates and a vision.
    sign_in @bob
    post vacation_date_proposals_path(trip), params: { date_proposal: { start_date: "2026-09-01", end_date: "2026-09-05" } }
    post vacation_visions_path(trip), params: { vision: { body: "A chill beach week" } }
    proposal = trip.date_proposals.last
    vision = trip.visions.last

    # Alice votes for the dates.
    sign_in @alice
    post vote_date_proposal_path(proposal)
    assert proposal.reload.voted_by?(@alice)

    # A non-author can't lock in.
    sign_in @bob
    patch lock_in_date_proposal_path(proposal)
    assert_response :forbidden
    assert_nil trip.reload.start_date

    # The author locks in both, then starts planning.
    sign_in @alice
    patch lock_in_date_proposal_path(proposal)
    patch lock_in_vision_path(vision)
    trip.reload
    assert_equal Date.new(2026, 9, 1), trip.start_date
    assert_equal Date.new(2026, 9, 5), trip.end_date
    assert_equal "A chill beach week", trip.description

    patch begin_planning_vacation_path(trip)
    assert trip.reload.planning?
  end

  test "a date proposal can carry a short note, shown on others' cards" do
    trip = @alice.vacations.create!(name: "Idea", status: :preplan)
    trip.memberships.create!(user: @bob, role: :tourist, status: :accepted)
    sign_in @alice
    post vacation_date_proposals_path(trip), params: {
      date_proposal: { start_date: "2026-09-01", end_date: "2026-09-05", note: "long weekend, avoids exams" }
    }
    assert_equal "long weekend, avoids exams", trip.date_proposals.last.note

    sign_in @bob # Bob sees Alice's proposal as an "others" card, note shown as text
    get vacation_path(trip)
    assert_select "[data-tabs-target='panel'][data-tab-name='dates']", text: /long weekend, avoids exams/
  end

  test "each person has a single date proposal; a second create is rejected" do
    trip = @alice.vacations.create!(name: "Idea", status: :preplan)
    sign_in @alice
    post vacation_date_proposals_path(trip), params: { date_proposal: { start_date: "2026-09-01", end_date: "2026-09-05" } }
    assert_no_difference -> { DateProposal.count } do
      post vacation_date_proposals_path(trip), params: { date_proposal: { start_date: "2026-10-01", end_date: "2026-10-05" } }
    end
  end

  test "editing your date proposal resets its votes; a non-proposer can't edit it" do
    trip = @alice.vacations.create!(name: "Idea", status: :preplan)
    trip.memberships.create!(user: @bob, role: :tourist, status: :accepted)
    sign_in @alice
    post vacation_date_proposals_path(trip), params: { date_proposal: { start_date: "2026-09-01", end_date: "2026-09-05" } }
    proposal = trip.date_proposals.last

    sign_in @bob
    post vote_date_proposal_path(proposal)
    assert_equal 1, proposal.reload.vote_count

    # Bob can't edit Alice's proposal.
    patch date_proposal_path(proposal), params: { date_proposal: { start_date: "2026-10-01", end_date: "2026-10-05" } }
    assert_response :forbidden
    assert_equal Date.new(2026, 9, 1), proposal.reload.start_date

    # Alice edits hers → the vote resets.
    sign_in @alice
    patch date_proposal_path(proposal), params: { date_proposal: { start_date: "2026-09-02", end_date: "2026-09-06" } }
    assert_equal Date.new(2026, 9, 2), proposal.reload.start_date
    assert_equal 0, proposal.vote_count
  end

  test "you can vote for your own proposal" do
    trip = @alice.vacations.create!(name: "Idea", status: :preplan)
    sign_in @alice
    post vacation_date_proposals_path(trip), params: { date_proposal: { start_date: "2026-09-01", end_date: "2026-09-05" } }
    proposal = trip.date_proposals.last

    post vote_date_proposal_path(proposal)
    assert proposal.reload.voted_by?(@alice)
    assert_equal 1, proposal.vote_count
  end

  test "the dates panel shows a vote tally and crowns the current leader" do
    carol = users(:carol)
    trip = @alice.vacations.create!(name: "Idea", status: :preplan)
    trip.memberships.create!(user: @bob, role: :tourist, status: :accepted)
    trip.memberships.create!(user: carol, role: :tourist, status: :accepted)
    bob_proposal = trip.date_proposals.create!(proposed_by: @bob, start_date: Date.new(2026, 9, 1), end_date: Date.new(2026, 9, 5))
    trip.date_proposals.create!(proposed_by: carol, start_date: Date.new(2026, 10, 1), end_date: Date.new(2026, 10, 3))
    bob_proposal.toggle_vote(@alice) # 1 of 3 have voted; bob's is leading

    sign_in @alice
    get vacation_path(trip)
    panel = "[data-tabs-target='panel'][data-tab-name='dates']"
    assert_select panel, text: /1 of 3 people voted on the dates/
    # Exactly one card is crowned (the leader), not the zero-vote one.
    assert_select "#{panel} .suggestion-chip", text: /Most votes/, count: 1
  end

  test "begin_planning is rejected until dates and vision are both set" do
    trip = @alice.vacations.create!(name: "Idea", status: :preplan)
    sign_in @alice
    patch begin_planning_vacation_path(trip)
    assert trip.reload.preplan?, "cannot start planning without dates and a vision"
  end
end
