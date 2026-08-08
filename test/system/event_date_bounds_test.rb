require "application_system_test_case"

class EventDateBoundsTest < ApplicationSystemTestCase
  setup do
    @beach = vacations(:beach) # Aug 1–8, author alice, guide bob
    @rome = @beach.events.create!(name: "Rome", kind: :place, all_day: true,
                                  starts_at: Date.new(2026, 8, 2), ends_at: Date.new(2026, 8, 4))
    sign_in_as users(:bob)
  end

  test "activity scheduling inputs clamp to the trip, then to the chosen place, live" do
    visit new_vacation_event_path(@beach, kind: "activity")

    # Not in a place → clamps to the trip's range (Aug 1–8).
    assert_selector "input[name='event[start_at_local]'][min='2026-08-01T00:00'][max='2026-08-08T23:59']"

    # Choosing Rome (Aug 2–4) re-clamps the pickers to the place, without reload.
    select "Rome", from: "Part of a place (optional)"
    assert_selector "input[name='event[start_at_local]'][min='2026-08-02T00:00'][max='2026-08-04T23:59']"

    # Back to no place → back to the trip's range.
    select "— Not in a place —", from: "Part of a place (optional)"
    assert_selector "input[name='event[start_at_local]'][min='2026-08-01T00:00'][max='2026-08-08T23:59']"
  end
end
