require "test_helper"

class EventsHelperTest < ActionView::TestCase
  setup { @vacation = vacations(:beach) }

  def event(**attrs)
    @vacation.events.build(name: "E", **attrs)
  end

  test "inserts one noon marker between morning and afternoon events on a day" do
    morning = event(starts_at: Time.zone.local(2026, 8, 2, 9))
    afternoon = event(starts_at: Time.zone.local(2026, 8, 2, 15))

    rows = event_timeline_rows([ morning, afternoon ])

    assert_equal [ :day, :event, :noon, :event ], rows.map { |r| r[:type] }
  end

  test "no noon marker when the day's events don't cross noon" do
    rows = event_timeline_rows([
      event(starts_at: Time.zone.local(2026, 8, 2, 14)),
      event(starts_at: Time.zone.local(2026, 8, 2, 16))
    ])

    assert_equal [ :day, :event, :event ], rows.map { |r| r[:type] }
  end

  test "each day gets its own marker and unscheduled events get a header" do
    rows = event_timeline_rows([
      event(starts_at: Time.zone.local(2026, 8, 2, 10)),
      event(starts_at: Time.zone.local(2026, 8, 3, 10)),
      event(starts_at: nil)
    ])

    assert_equal [ :day, :event, :day, :event, :unscheduled, :event ], rows.map { |r| r[:type] }
  end

  test "all-day events don't trigger a noon marker" do
    rows = event_timeline_rows([
      event(all_day: true, starts_at: Time.zone.local(2026, 8, 2)),
      event(starts_at: Time.zone.local(2026, 8, 2, 15))
    ])

    assert_equal [ :day, :event, :event ], rows.map { |r| r[:type] }
  end
end
