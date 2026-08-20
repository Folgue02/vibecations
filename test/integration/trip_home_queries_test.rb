require "test_helper"

# Home is the landing tab and its panel ships in the HTML on *every* tab, so its
# widgets render on essentially every trip visit. They all read from one
# TripHome built out of the collections the controller already loaded.
#
# Two guards, because they catch different things:
#
#   * a **ceiling** on the whole trip-page render, so the page can't drift up. It
#     is high because most of it isn't Home — the Finances panel calls
#     Vacation#cost (and through it #counted_cost_lines) over and over, each call
#     re-asking for the same rows. That's pre-existing and out of this stage's
#     scope; it is why TripHome derives its own figures from loaded arrays
#     instead of calling those methods.
#   * a **scaling** assertion: between two already-large trips the count must not
#     move at all. A per-row query shows up here even though the ceiling has
#     headroom.
#
# TripHome's own cost is pinned separately and precisely in
# test/services/trip_home_test.rb.
class TripHomeQueriesTest < ActionDispatch::IntegrationTest
  # Measured at 111 for the trip built below. Headroom, not slack: if a change
  # pushes past this, find out which widget started querying before raising it.
  #
  # Read this number for what it is. Most of those 111 are the *Finances* panel
  # re-calling Vacation#cost (and through it counted_cost_lines) — pre-existing,
  # and the reason TripHome derives its own figures instead. So this ceiling is a
  # page-level canary, NOT a budget for Home: a widget could start querying and
  # still slip under it. The real guards on TripHome are the zero-query
  # assertion and the "twice the itinerary, same count" test in
  # test/services/trip_home_test.rb.
  QUERY_CEILING = 125

  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @beach = vacations(:beach)
    sign_in @alice
    populate!(@beach)
  end

  test "a trip-page render stays under the query ceiling with Home's widgets on it" do
    get vacation_path(@beach) # warm autoloading, the schema cache, Warden

    count = count_queries { get vacation_path(@beach) }
    assert_response :success
    assert_select ".home-grid" # the widgets really were rendered
    assert count <= QUERY_CEILING,
           "the trip page rendered #{count} queries, over the #{QUERY_CEILING} ceiling."
  end

  test "twice the itinerary does not mean more queries" do
    add_itinerary!(12)
    get vacation_path(@beach)
    small = count_queries { get vacation_path(@beach) }

    add_itinerary!(12)
    get vacation_path(@beach)
    large = count_queries { get vacation_path(@beach) }

    assert_equal small, large,
                 "doubling the itinerary changed the query count by #{large - small} — that's an N+1."
  end

  private

  # A trip with something for every widget: warnings, cost, a target, pledges,
  # suggestions and chat.
  def populate!(vacation)
    vacation.update!(budget: 900)
    vacation.cost_lines.create!(amount: 120, category: :transport)
    vacation.events.first.cost_lines.create!(amount: 200, category: :tickets)
    vacation.stays.create!(name: "Seaside villa", start_date: vacation.start_date,
                           end_date: vacation.start_date + 2, price: 300)
    vacation.stays.create!(name: "Cabin", start_date: vacation.start_date + 4,
                           end_date: vacation.start_date + 5, suggested_by: @bob, status: :suggested)
    vacation.events.create!(name: "Museum", kind: :activity, suggested_by: @bob, status: :suggested)
    vacation.pledges.create!(user: @alice, amount: 250)
    vacation.pledges.create!(user: @bob, amount: 150)
    channel = vacation.general_conversation
    3.times { |i| channel.messages.create!(user: @bob, body: "Message #{i}") }
    channel.messages.create!(user: @bob, body: "Alice joined the trip", system: true)
  end

  def add_itinerary!(count)
    count.times do |i|
      event = @beach.events.create!(name: "Extra #{i}#{SecureRandom.hex(2)}", kind: :activity,
                                    starts_at: @beach.start_date + (i % 7), all_day: true)
      event.cost_lines.create!(amount: 10, category: :food)
      @beach.stays.create!(name: "Extra stay #{i}#{SecureRandom.hex(2)}", start_date: @beach.start_date,
                           end_date: @beach.start_date + 1, price: 20)
    end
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
