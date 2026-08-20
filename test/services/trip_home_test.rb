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

  test "phases other than planning state no pace yet" do
    @vacation.update!(status: :on_course)
    assert_nil build.pace_label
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
    end

    assert_equal 0, queries,
                 "TripHome asked #{queries} questions of the database it should have derived."
  end

  private

  # Built the way the controller builds it: from collections that are already
  # loaded, with the events' cost lines preloaded (TripPage does this too — drop
  # that `includes` there and the cost figure goes N+1).
  def build(user: @alice)
    events = @vacation.events.includes(:cost_lines).to_a
    stays = @vacation.stays.to_a
    pledges = @vacation.pledges.to_a
    @vacation.cost_lines.load

    TripHome.new(vacation: @vacation, user: user, warnings: VacationWarnings.new(@vacation),
                 events: events, stays: stays, pledges: pledges,
                 conversation: @vacation.general_conversation)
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
