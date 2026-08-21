require "test_helper"

# TripHome is the one object Home's widgets read from. Two things are pinned
# here: the numbers it derives, and the fact that it derives them **without
# asking the database** — everything but the chat teaser comes out of the
# collections the controller already loaded.
class TripHomeTest < ActiveSupport::TestCase
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @vacation = vacations(:beach) # planning, Aug 1–8 2026
  end

  # ---- Pace -------------------------------------------------------------

  test "the pace label counts down to the start date" do
    @vacation.update!(start_date: Date.current + 6, end_date: Date.current + 12)
    assert_equal "6 days to go", build.pace_label

    @vacation.update!(start_date: Date.current + 1)
    assert_equal "1 day to go", build.pace_label

    @vacation.update!(start_date: Date.current)
    assert_equal "Starts today", build.pace_label

    @vacation.update!(start_date: Date.current - 2)
    assert_equal "Start date passed", build.pace_label
  end

  test "an on-course trip states where it is in the trip" do
    @vacation.update!(status: :on_course, start_date: Date.current - 2, end_date: Date.current + 5)
    assert_equal "Day 3 of 8", build.pace_label

    # Still running past the end date: the position is real, the total isn't.
    @vacation.update!(end_date: Date.current - 1)
    assert_equal "Day 3", build.pace_label
  end

  test "preplan and finished trips state no pace" do
    @vacation.update!(status: :finished)
    assert_nil build.pace_label

    idea = Vacation.create!(name: "Idea", author: @alice, status: :preplan)
    assert_nil TripHome.new(vacation: idea, user: @alice, warnings: VacationWarnings.new(idea)).pace_label
  end

  # ---- Money ------------------------------------------------------------

  test "cost counts confirmed content only, and the trip's own lines always" do
    @vacation.cost_lines.create!(amount: 100, category: :transport)
    @vacation.events.first.cost_lines.create!(amount: 50, category: :tickets)
    suggestion = @vacation.events.create!(name: "Museum", kind: :activity,
                                          suggested_by: @bob, status: :suggested)
    suggestion.cost_lines.create!(amount: 999, category: :tickets)
    @vacation.stays.create!(name: "Villa", start_date: @vacation.start_date,
                            end_date: @vacation.start_date + 1, price: 200)
    @vacation.stays.create!(name: "Cabin", start_date: @vacation.start_date + 3,
                            end_date: @vacation.start_date + 4, price: 500,
                            suggested_by: @bob, status: :suggested)

    assert_equal 350, build.cost
    assert_equal @vacation.cost, build.cost # same answer as the model's own
  end

  test "the axis runs to the largest of cost, target and pledged" do
    @vacation.cost_lines.create!(amount: 300, category: :misc)
    @vacation.update!(budget: 200)
    @vacation.pledges.create!(user: @alice, amount: 100)

    home = build
    assert_equal 300, home.money_axis_max
    assert_equal 100.0, home.axis_pct(home.cost)
    assert_in_delta 66.7, home.axis_pct(home.budget), 0.1
    assert home.over_target?
  end

  test "a zero target is no target" do
    @vacation.update!(budget: 0)
    assert_not build.target?
    assert_not build.over_target?
  end

  test "with no pledges nothing is marked for funds" do
    @vacation.update!(budget: 500)
    assert_not build.pledged?
    assert build.target?
  end

  # ---- Coverage ---------------------------------------------------------

  test "coverage counts uncovered nights and days with nothing on them" do
    # Aug 1–8: 7 nights, 8 days. Fixtures schedule an activity on Aug 2 and a
    # place on Aug 3 — both count as something planned, so 6 days are empty.
    @vacation.stays.create!(name: "Villa", start_date: @vacation.start_date,
                            end_date: @vacation.start_date + 3)

    home = build
    assert_equal 4, home.uncovered_nights.size
    assert_equal 6, home.empty_days.size
    assert_not home.fully_covered?
  end

  test "an open-ended trip has no coverage to state" do
    @vacation.update!(end_date: nil)
    home = build
    assert_not home.coverage_known?
    assert_empty home.uncovered_nights
    assert_empty home.empty_days
  end

  # ---- Suggestions ------------------------------------------------------

  test "an approver sees everything waiting, a tourist only their own" do
    carol = users(:carol)
    @vacation.memberships.create!(user: carol, role: :tourist, status: :accepted)
    @vacation.events.create!(name: "Museum", kind: :activity, suggested_by: @bob, status: :suggested)
    @vacation.stays.create!(name: "Cabin", start_date: @vacation.start_date,
                            end_date: @vacation.start_date + 1,
                            suggested_by: carol, status: :suggested)

    author = build(user: @alice)
    assert author.approver?
    assert_equal 2, author.suggestions.size

    tourist = build(user: carol)
    assert_not tourist.approver?
    assert_equal [ "Cabin" ], tourist.suggestions.map(&:name)
    assert_equal "stays", tourist.suggestions_tab
  end

  test "nobody with nothing pending gets a suggestions card" do
    assert_not build(user: users(:carol)).suggestions?
  end

  # ---- Chat -------------------------------------------------------------

  test "the teaser is the last two real messages, oldest first" do
    channel = @vacation.general_conversation
    %w[one two three].each { |body| channel.messages.create!(user: @bob, body: body) }
    channel.messages.create!(user: @bob, body: "Bob joined the trip", system: true)

    assert_equal %w[two three], build.recent_messages.map(&:body)
  end

  # ---- Preplan ----------------------------------------------------------

  test "nobody is waited on for a question nobody has asked" do
    home = build
    assert_not home.proposals?
    assert_empty home.awaiting_dates
    assert_empty home.awaiting_vision
    assert_not home.waiting_on_anyone?
  end

  test "who we're waiting on is counted per kind, and once per person" do
    proposal = @vacation.date_proposals.create!(proposed_by: @bob, start_date: Date.current + 10,
                                                end_date: Date.current + 14)
    proposal.toggle_vote(@bob)
    @vacation.visions.create!(proposed_by: @bob, body: "Slow and food-focused")

    home = build
    assert_equal [ @alice ], home.awaiting_dates       # bob voted, alice hasn't
    assert_equal [ @alice, @bob ], home.awaiting_vision # nobody has voted on a vision
    assert_equal [ @alice, @bob ], home.awaiting_people # alice is waited on once, not twice
  end

  test "the standing names the front-runner and its margin" do
    early = proposal_by(@alice, Date.current + 10)
    proposal_by(@bob, Date.current + 30)
    early.toggle_vote(@alice)
    early.toggle_vote(@bob)

    standing = build.date_standing
    assert_equal early, standing.leader
    assert_equal 2, standing.votes
    assert_equal 2, standing.margin
    assert_equal 0, standing.tied_with
    assert_equal 2, standing.total
  end

  test "a tie has no front-runner to be ahead of" do
    mine = proposal_by(@alice, Date.current + 10)
    theirs = proposal_by(@bob, Date.current + 30)
    mine.toggle_vote(@alice)
    theirs.toggle_vote(@bob)

    standing = build.date_standing
    assert_equal 1, standing.tied_with
    assert_equal 0, standing.margin
  end

  test "proposals with no votes yet still have something to say" do
    proposal_by(@alice, Date.current + 10)
    proposal_by(@bob, Date.current + 30)

    standing = build.date_standing
    assert_nil standing.leader
    assert_equal 2, standing.total
  end

  # ---- On course --------------------------------------------------------

  test "right now is the activity that started most recently and hasn't ended" do
    day = around_today!
    activity("Morning swim", day, "09:00", "11:00")
    lunch = activity("Long lunch", day, "12:30", "14:30")
    activity("Sunset walk", day, "19:00", "21:00")
    start_trip!

    home = build(today: day, now: Time.zone.parse("#{day} 13:00"))
    assert_equal lunch, home.right_now
    assert_equal [ "Morning swim", "Long lunch", "Sunset walk" ], home.today_activities.map(&:name)
  end

  test "an activity with no end is bounded, and all-day ones are never 'right now'" do
    # The app never asks for a duration, so an open-ended item has to be assumed
    # to end somewhere. It must not be end-of-day: "Right now" is the loudest
    # card on the page and would go on claiming a 15:00 item was underway at
    # 22:00, hours after everyone had left.
    day = around_today!
    open_ended = activity("Beach afternoon", day, "15:00", nil)
    all_day = @vacation.events.create!(name: "Festival", kind: :activity, all_day: true, starts_at: day)
    start_trip!

    assert_equal open_ended, build(today: day, now: Time.zone.parse("#{day} 16:30")).right_now
    assert_nil build(today: day, now: Time.zone.parse("#{day} 22:00")).right_now

    home = build(today: day, now: Time.zone.parse("#{day} 16:30"))
    assert_includes home.today_activities, all_day
    assert_equal all_day, home.today_activities.first # all-day items head the list
  end

  test "an open-ended activity stops being 'right now' once the next one starts" do
    day = around_today!
    activity("Museum", day, "10:00", nil)
    later = activity("Lunch", day, "11:00", "12:00")
    start_trip!

    # 11:30 is inside the 3h fallback window of the 10:00 item, but Lunch has
    # started — so the museum visit is over in practice.
    assert_equal later, build(today: day, now: Time.zone.parse("#{day} 11:30")).right_now
  end

  test "a distant next activity doesn't stretch an open-ended one's window" do
    # Both bounds are ceilings. Taking the later of the two would let a lunch
    # eight hours away keep a 10:00 open-ended item "underway" all afternoon.
    day = around_today!
    activity("Museum", day, "10:00", nil)
    activity("Late dinner", day, "20:00", "22:00")
    start_trip!

    assert_nil build(today: day, now: Time.zone.parse("#{day} 15:00")).right_now
  end

  test "an activity that ran past midnight is timed by its end, and drops off once it is over" do
    day = around_today!
    night_bus = @vacation.events.create!(name: "Night bus", kind: :activity,
                                         starts_at: Time.zone.parse("#{day - 1} 22:00"),
                                         ends_at: Time.zone.parse("#{day} 02:00"))
    morning = activity("Breakfast", day, "08:00", "09:00")
    start_trip!

    # Still running: it heads the day, because that is where the day picks up.
    running = build(today: day, now: Time.zone.parse("#{day} 01:00"))
    assert_equal [ night_bus, morning ], running.today_activities
    assert_equal night_bus, running.right_now

    # Over: it is not "on today" at all — printing its 22:00 start would read as
    # tonight, and it would sort above everything that actually is.
    assert_equal [ morning ], build(today: day, now: Time.zone.parse("#{day} 12:00")).today_activities
  end

  test "nothing underway leaves right now empty, and a free day leaves today empty" do
    day = around_today!
    activity("Breakfast", day, "08:00", "09:00")
    start_trip!

    assert_nil build(today: day, now: Time.zone.parse("#{day} 18:00")).right_now
    assert_empty build(today: day + 1, now: Time.zone.parse("#{day + 1} 10:00")).today_activities
  end

  test "arrivals and departures cover today and tomorrow only, in the order they happen" do
    day = around_today!
    @vacation.travel_plans.create!(user: @alice, arrival_on: day, arrival_time: "14:30")
    @vacation.travel_plans.create!(user: @bob, arrival_on: day - 3, departure_on: day + 1)
    start_trip!

    moves = build(today: day).travel_moves
    assert_equal [ [ @alice, :arrival ], [ @bob, :departure ] ], moves.map { |m| [ m.user, m.kind ] }
    assert_equal day, moves.first.on
  end

  test "tonight's stay is the confirmed one you're checked into" do
    day = around_today!
    stay = @vacation.stays.create!(name: "Villa", start_date: day - 1, end_date: day + 2)
    cabin = @vacation.stays.create!(name: "Cabin", start_date: day + 2, end_date: day + 3)
    start_trip!
    assert_equal stay, build(today: day).tonight_stay

    # The villa's check-out day is the cabin's check-in day.
    assert_equal cabin, build(today: day + 2).tonight_stay

    # And the last check-out day is covered by nobody.
    assert_nil build(today: day + 3).tonight_stay
  end

  test "a suggested stay doesn't put a roof over anyone" do
    day = around_today!
    @vacation.stays.create!(name: "Maybe", start_date: day - 1, end_date: day + 2,
                            suggested_by: @bob, status: :suggested)
    start_trip!
    assert_nil build(today: day).tonight_stay
  end

  # ---- Finished ---------------------------------------------------------

  test "best loved is the best balance, not the loudest" do
    carol = users(:carol)
    loved = @vacation.events.create!(name: "Sunset swim", kind: :activity)
    divisive = @vacation.events.create!(name: "The big hike", kind: :activity)
    loved.reactions.create!(user: @alice, reaction: "beautiful")
    loved.reactions.create!(user: @bob, reaction: "fun")
    divisive.reactions.create!(user: @alice, reaction: "fun")
    divisive.reactions.create!(user: @bob, reaction: "fun")
    divisive.reactions.create!(user: carol, reaction: "tiring")
    @vacation.update!(status: :finished)

    home = build
    assert_equal loved, home.best_loved # balance 2 beats balance 1, though it has fewer positives
    assert_equal 2, home.best_loved_positive
    assert_equal 0, home.best_loved_negative
    assert_equal 5, home.reaction_total
  end

  test "nothing net-positive wins nothing" do
    panned = @vacation.events.create!(name: "The queue", kind: :activity)
    panned.reactions.create!(user: @alice, reaction: "boring")
    @vacation.update!(status: :finished)
    assert_nil build.best_loved
  end

  test "a trip with reactions switched off states none of it" do
    loved = @vacation.events.create!(name: "Sunset swim", kind: :activity)
    loved.reactions.create!(user: @alice, reaction: "fun")
    @vacation.update!(status: :finished, reactions_enabled: false)

    home = build
    assert_nil home.best_loved
    assert_equal 0, home.reaction_total
  end

  test "days per person come from a shared travel plan, and are blank without one" do
    @vacation.travel_plans.create!(user: @bob, arrival_on: @vacation.start_date,
                                   departure_on: @vacation.start_date + 3)
    home = build
    assert_equal 4, home.days_for(@bob)
    assert_nil home.days_for(@alice)
  end

  test "a shared arrival with no departure runs to the trip's end" do
    @vacation.travel_plans.create!(user: @bob, arrival_on: @vacation.end_date - 1)
    assert_equal 2, build.days_for(@bob)
  end

  test "the totals come out of the loaded arrays" do
    @vacation.stays.create!(name: "Villa", start_date: @vacation.start_date,
                            end_date: @vacation.start_date + 3, price: 400)
    @vacation.cost_lines.create!(amount: 200, category: :misc)

    home = build
    assert_equal 8, home.trip_days                 # Aug 1–8 inclusive
    assert_equal 1, home.activity_count            # the fixtures' snorkeling
    assert_equal 1, home.place_count               # and the old town
    assert_equal 1, home.stay_count
    assert_equal 3, home.nights
    assert_equal 2, home.participant_count         # alice + bob
    assert_equal 300, home.per_person              # 600 planned, two people
  end

  # ---- The point of the object ------------------------------------------

  test "every widget's question is answered without a query" do
    @vacation.update!(budget: 900)
    @vacation.cost_lines.create!(amount: 100, category: :misc)
    20.times do |i|
      event = @vacation.events.create!(name: "Item #{i}", kind: :activity,
                                       starts_at: @vacation.start_date, all_day: true)
      event.cost_lines.create!(amount: 5, category: :food)
      @vacation.stays.create!(name: "Stay #{i}", start_date: @vacation.start_date,
                              end_date: @vacation.start_date + 1, price: 10)
    end
    @vacation.pledges.create!(user: @alice, amount: 400)

    home = build # constructing it loads the arrays it was handed

    queries = count_queries do
      home.cost
      home.funds
      home.money_axis_max
      home.axis_pct(home.cost)
      home.uncovered_nights
      home.empty_days
      home.suggestions
      home.pace_label
      # ---- stage 2b's questions, on the same terms ----
      home.awaiting_dates
      home.awaiting_vision
      home.date_standing
      home.vision_standing
      home.participant_count
      home.pending_invitations
      home.role_of(@alice)
      home.today_activities
      home.right_now
      home.travel_moves
      home.tonight_stay
      home.best_loved
      home.best_loved_ties
      home.reaction_total
      home.photos
      home.trip_days
      home.per_person
      home.days_for(@alice)
      [ home.activity_count, home.place_count, home.stay_count, home.nights ]
    end

    assert_equal 0, queries,
                 "TripHome asked #{queries} questions of the database it should have derived."
  end

  private

  # Built the way the controller builds it: from collections that are already
  # loaded, with the events' cost lines preloaded (TripPage does this too — drop
  # that `includes` there and the cost figure goes N+1).
  # A date proposal by +user+ starting on +from+, four days long.
  def proposal_by(user, from)
    @vacation.date_proposals.create!(proposed_by: user, start_date: from, end_date: from + 4)
  end

  # A timed activity on +day+. Created while the trip is still planning: once
  # it's on course, a *new* event may only be scheduled in the future.
  def activity(name, day, from, to)
    @vacation.events.create!(name: name, kind: :activity,
                             starts_at: Time.zone.parse("#{day} #{from}"),
                             ends_at: (Time.zone.parse("#{day} #{to}") if to))
  end

  # Move the trip's dates around today, while it's still planning — content is
  # validated against the trip's range, and a *new* event on a running trip may
  # only be scheduled in the future. Returns today.
  def around_today!
    @vacation.update!(start_date: Date.current - 3, end_date: Date.current + 3)
    Date.current
  end

  # Set the trip running, once its content exists.
  def start_trip!
    @vacation.update!(status: :on_course)
  end

  def build(user: @alice, today: Date.current, now: Time.current)
    events = @vacation.events.includes(:cost_lines, :parent, :reactions).to_a
    stays = @vacation.stays.includes(:reactions, { photos_attachments: :blob },
                                     { cover_photo_attachment: :blob }).to_a
    pledges = @vacation.pledges.to_a
    travel_plans = @vacation.travel_plans.includes(:user).to_a
    memberships = @vacation.memberships.includes(:user).to_a
    participants = [ @vacation.author ] + memberships.select(&:accepted?).map(&:user)
    date_proposals = @vacation.date_proposals.includes(:proposed_by, :votes).to_a
    visions = @vacation.visions.includes(:proposed_by, :votes).to_a
    @vacation.cost_lines.load

    TripHome.new(vacation: @vacation, user: user, warnings: VacationWarnings.new(@vacation),
                 events: events, stays: stays, pledges: pledges, travel_plans: travel_plans,
                 date_proposals: date_proposals, visions: visions,
                 participants: participants, memberships: memberships,
                 conversation: @vacation.general_conversation, today: today, now: now)
  end

  def count_queries
    count = 0
    subscriber = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
      next if %w[SCHEMA TRANSACTION].include?(payload[:name])

      count += 1
    end
    yield
    count
  ensure
    ActiveSupport::Notifications.unsubscribe(subscriber)
  end
end
