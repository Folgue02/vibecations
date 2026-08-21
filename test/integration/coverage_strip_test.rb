require "test_helper"

# The coverage strip renders in two places off the same TripHome: inside Home's
# Plan coverage card, and above the Events tab's itinerary. What's pinned here
# is the markup each of the two tracks' three states produces, where the density
# switches, and the fact that a row links into the item it names.
class CoverageStripTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)
    @bob = users(:bob)
    @beach = vacations(:beach) # planning, Aug 1–8 2026
    sign_in @alice
  end

  # ---- The night track ---------------------------------------------------

  test "each night is covered, open or not applicable" do
    @beach.stays.create!(name: "Villa", start_date: @beach.start_date,
                         end_date: @beach.start_date + 2)
    get vacation_path(@beach)

    assert_select "[data-home-card='coverage'] .cov-strip .cov-day", 8
    assert_select "[data-home-card='coverage'] .cov-strip .cov-night.is-covered", 2
    assert_select "[data-home-card='coverage'] .cov-strip .cov-night.is-uncovered", 5
    assert_select "[data-home-card='coverage'] .cov-strip .cov-night.is-none", 1
  end

  test "a suggested stay covers no night and a suggested event fills no day" do
    @beach.events.destroy_all
    @beach.stays.create!(name: "Maybe", start_date: @beach.start_date,
                         end_date: @beach.start_date + 2,
                         suggested_by: @bob, status: :suggested)
    @beach.events.create!(name: "Maybe museum", kind: :activity, all_day: true,
                          starts_at: @beach.start_date, suggested_by: @bob, status: :suggested)
    get vacation_path(@beach)

    assert_select "[data-home-card='coverage'] .cov-strip .cov-night.is-covered", 0
    assert_select "[data-home-card='coverage'] .cov-strip .cov-act.is-filled", 0
  end

  # ---- The activity track ------------------------------------------------

  # NB: the legend's swatches deliberately reuse the real track classes, so an
  # assertion on a state must be scoped to .cov-strip or it counts the key too.
  test "a day with items is filled and dotted, an empty one is not" do
    @beach.events.destroy_all
    3.times { |i| @beach.events.create!(name: "Thing #{i}", kind: :activity, all_day: true, starts_at: @beach.start_date) }
    get vacation_path(@beach)

    assert_select "[data-home-card='coverage'] .cov-strip .cov-act.is-filled", 1
    assert_select "[data-home-card='coverage'] .cov-strip .cov-act.is-filled .cov-dot", TripHome::COVERAGE_DOTS
    assert_select "[data-home-card='coverage'] .cov-strip .cov-act", 8
  end

  # ---- Density -----------------------------------------------------------

  test "density switches at its boundaries, and only the dense strip is ruled" do
    { 12 => "roomy", 13 => "tight", 20 => "tight", 21 => "dense" }.each do |days, density|
      @beach.update!(end_date: @beach.start_date + days - 1)
      get vacation_path(@beach)

      assert_select "[data-home-card='coverage'] .cov[data-cov-density=?]", density
      assert_select "[data-home-card='coverage'] .cov-month", density == "dense" ? { minimum: 1 } : false
      # The dense strip's day numbers are hidden in CSS, not dropped from the
      # markup — they are what a screen reader reads if it reaches the column.
      assert_select "[data-home-card='coverage'] .cov-num", days
    end
  end

  # ---- Where it appears --------------------------------------------------

  test "the strip is absent when there is no span to draw" do
    @beach.update!(end_date: nil)
    get vacation_path(@beach)

    assert_select ".cov-strip", 0
    assert_select "[data-home-card='coverage']", text: /no end date yet/
  end

  test "the Events tab carries the same strip, stating only what is missing" do
    get vacation_path(@beach, tab: "events")

    assert_select "[data-events-coverage] .cov-strip .cov-day", 8
    # Row 1 already counts the days and the items; this states the gaps.
    assert_select "[data-events-coverage]", text: /uncovered/
    assert_select "[data-events-coverage]", text: /item/, count: 0
  end

  # ---- The day panel -----------------------------------------------------

  test "a day's row names its item and links to it" do
    @beach.events.destroy_all
    event = @beach.events.create!(name: "Harbour walk", kind: :activity, all_day: true,
                                  starts_at: @beach.start_date)
    @beach.stays.create!(name: "Villa", start_date: @beach.start_date,
                         end_date: @beach.start_date + 1)
    get vacation_path(@beach)

    assert_select "[data-home-card='coverage'] .cov-detail:first-of-type" do
      assert_select "a[href=?]", event_path(event), text: "Harbour walk"
      assert_select "a[href=?]", stay_path(@beach.stays.first), text: "Villa"
    end
    # On Home the row is a full navigation: /events/:id lands on the Events tab
    # with the sheet open, which is where the item is owned.
    assert_select "[data-home-card='coverage'] .cov-detail a[data-turbo-frame]", 0
    # On the Events tab the same row opens the sheet in place.
    get vacation_path(@beach, tab: "events")
    assert_select "[data-events-coverage] .cov-detail a[data-turbo-frame='modal'][href=?]", event_path(event)
  end

  test "an empty day says so, and on Home that is a door into Events" do
    @beach.events.destroy_all
    get vacation_path(@beach)

    assert_select "[data-home-card='coverage'] .cov-empty a[href=?]",
                  vacation_path(@beach, tab: "events"), text: /Nothing planned/
  end

  test "the last day says it needs no night" do
    get vacation_path(@beach)
    assert_select "[data-home-card='coverage'] .cov-detail:last-of-type .cov-stay.is-none",
                  text: /no night needed/
  end

  # ---- Reachable without a mouse -----------------------------------------

  test "every column is a button with a name that states the whole day" do
    @beach.events.destroy_all
    @beach.stays.create!(name: "Villa", start_date: @beach.start_date,
                         end_date: @beach.start_date + 1)
    get vacation_path(@beach)

    assert_select "[data-home-card='coverage'] .cov-strip[role='toolbar']"
    assert_select "[data-home-card='coverage'] button.cov-day[aria-label=?]",
                  "Day 1, Saturday 1 August. Stay: Villa. Nothing planned."
    assert_select "[data-home-card='coverage'] button.cov-day[aria-label=?]",
                  "Day 3, Monday 3 August. No stay booked for this night. Nothing planned."
    # One tab stop for the strip; the arrow keys walk it from there.
    assert_select "[data-home-card='coverage'] .cov-day[tabindex='0']", 1
  end
end
