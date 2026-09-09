require "test_helper"

# A trip page is rendered far more often than it used to be — everyone watching a
# trip re-renders it whenever anyone changes anything (see BroadcastsTripRefresh).
# So the page's cost has to stay flat as a trip fills up: a query *per event* is
# invisible on a fixture and ruinous on a real trip.
class TripPageQueriesTest < ActionDispatch::IntegrationTest
  setup do
    @beach = vacations(:beach)
    @bob = users(:bob)
    sign_in @bob
  end

  test "the trip page costs the same whether a trip has 5 items or 25" do
    add_items(5)
    get vacation_path(@beach) # warm: first render loads the schema, translations, …
    small = queries_for { get vacation_path(@beach) }

    add_items(20)
    big = queries_for { get vacation_path(@beach) }

    assert_operator @beach.events.count, :>, 25, "the second trip should be much fuller"
    # Not an absolute ceiling — a query count is allowed to change. What must not
    # happen is that it grows *with the content*: that is an N+1, and the fix is
    # an `includes`, not a bigger number here.
    assert_operator big, :<=, small + 5,
      "#{big - small} extra queries for 20 more items — something is querying per item"
  end

  private

  def add_items(count)
    count.times do |i|
      event = @beach.events.create!(name: "Thing #{@beach.events.count}#{i}", kind: :activity,
                                    created_by: @bob, starts_at: Time.zone.parse("2026-08-03 09:00") + i.hours,
                                    latitude: 38.7, longitude: -9.1, location: "Somewhere")
      event.cost_lines.create!(amount: 10, category: :food)
      event.reactions.create!(user: @bob, reaction: Event::REACTIONS.keys.first)
    end
  end

  def queries_for
    count = 0
    subscription = ActiveSupport::Notifications.subscribe("sql.active_record") do |*, payload|
      count += 1 unless payload[:name].to_s.match?(/SCHEMA|TRANSACTION/)
    end
    yield
    count
  ensure
    ActiveSupport::Notifications.unsubscribe(subscription)
  end
end
