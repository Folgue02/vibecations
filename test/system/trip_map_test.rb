require "application_system_test_case"

class TripMapTest < ApplicationSystemTestCase
  setup do
    @vacation = vacations(:beach) # Aug 1 – Aug 8, author alice
    @place = @vacation.events.create!(name: "Lisbon", kind: :place, status: :confirmed, all_day: true,
      created_by: @vacation.author, starts_at: @vacation.start_date, ends_at: @vacation.start_date + 3,
      location: "Lisbon", latitude: 38.7223, longitude: -9.1393)
    @activity = @vacation.events.create!(name: "Sintra day trip", kind: :activity, status: :confirmed,
      starts_at: (@vacation.start_date + 4).to_time + 9.hours, created_by: @vacation.author,
      location: "Sintra", latitude: 38.7979, longitude: -9.3907)
    @stay = @vacation.stays.create!(name: "Alfama Apartment", start_date: @vacation.start_date,
      end_date: @vacation.start_date + 4, created_by: @vacation.author,
      address: "Alfama", latitude: 38.7139, longitude: -9.1275, price: 600)
    sign_in_as users(:alice)
  end

  def counts
    all("[data-map-filter-target='count']").map(&:text)
  end

  def open_map
    visit vacation_path(@vacation, tab: "map")
    assert_selector ".map-canvas", visible: true
  end

  test "the map is the page — no card, no padding, and it fills the column" do
    open_map
    gap = page.evaluate_script(<<~JS)
      (() => {
        const canvas = document.querySelector(".map-canvas").getBoundingClientRect()
        const main = document.querySelector(".trip-main").getBoundingClientRect()
        return JSON.stringify({ left: Math.round(canvas.left - main.left),
                                bottom: Math.round(main.bottom - canvas.bottom),
                                radius: getComputedStyle(document.querySelector(".map-canvas")).borderTopLeftRadius })
      })()
    JS
    assert_equal({ "left" => 0, "bottom" => 0, "radius" => "0px" }, JSON.parse(gap))
  end

  test "the day range filters by overlap, not by start" do
    open_map
    assert_text "Whole trip"
    assert_equal [ "1", "1", "1", "0" ], counts

    # Aug 3: the place (Aug 1–4) and the stay (Aug 1–5) both began earlier and are
    # still running, so they stay. Filtering on start date would empty this.
    find(".map-day[data-index='2']").click
    assert_text "Aug 3"
    assert_equal [ "1", "0", "1", "0" ], counts

    # Tapping a later day extends rather than jumping, so this is Aug 3 – Aug 5 —
    # and the place, which ended on the 4th, is still inside it.
    find(".map-day[data-index='4']").click
    assert_text "Aug 3 – Aug 5"
    assert_equal [ "1", "1", "1", "0" ], counts

    # Tapping inside collapses to that day alone. Now the place is genuinely past:
    # it ends at 23:59:59.999 on the 4th and this window opens at midnight on the
    # 5th. One millisecond decides it, which is why the boundary is integer maths.
    find(".map-day[data-index='4']").click
    assert_text "Aug 5"
    assert_no_text "Aug 3 – Aug 5"
    assert_equal [ "0", "1", "1", "0" ], counts
  end

  test "a tap outside the range extends it, a tap inside collapses it" do
    open_map
    find(".map-day[data-index='2']").click
    assert_text "Aug 3"

    find(".map-day[data-index='5']").click            # later: extend forward
    assert_text "Aug 3 – Aug 6"
    find(".map-day[data-index='0']").click            # earlier: extend backward
    assert_text "Aug 1 – Aug 6"
    find(".map-day[data-index='3']").click            # inside: collapse to it
    assert_text "Aug 4"
    assert_no_text "Aug 1 – Aug 6"
  end

  test "turning a type off hides its pins but keeps its colour key" do
    open_map
    # Scoped to this map: every event and stay card carries its own directions
    # map, so a document-wide count picks up their markers too.
    shown = -> { page.evaluate_script("document.querySelectorAll('.map-canvas .leaflet-marker-icon').length") }
    assert_equal 3, shown.call

    find(".map-type[data-group='stay']").click
    chip = find(".map-type[data-group='stay'][aria-pressed='false']")
    assert_equal 2, shown.call
    # The count still reports what is in range — the type has not stopped existing.
    assert_equal "1", chip.find("[data-map-filter-target='count']").text
  end

  test "filtering to nothing says so, and offers the way back" do
    open_map
    MapsHelper::MAP_GROUPS.each { |g| find(".map-type[data-group='#{g[:key]}']").click }

    assert_text "Nothing in this range"
    assert_selector ".map-veil", visible: true
    click_button "Show the whole trip"

    assert_no_text "Nothing in this range"
    assert_equal [ "1", "1", "1", "0" ], counts, "the escape hatch brings the types back too"
  end

  test "a trip with nothing pinned says that, not that the filter is wrong" do
    @vacation.events.destroy_all
    @vacation.stays.destroy_all
    open_map

    assert_text "Nothing to put on the map yet"
    assert_no_text "Nothing in this range"
  end

  test "Events sends you here rather than carrying its own map" do
    visit vacation_path(@vacation, tab: "events")
    assert_no_selector ".map-canvas", visible: true
    click_link "View on map"

    assert_selector ".map-canvas", visible: true
    assert_text "Whole trip"
  end
  test "a long trip's days stay readable and scroll instead of shrinking" do
    @vacation.update!(end_date: @vacation.start_date + 34)   # five weeks
    open_map

    metrics = JSON.parse(page.evaluate_script(<<~JS))
      (() => {
        const cells = [...document.querySelectorAll(".map-day")]
        const track = document.querySelector(".strip-track")
        return JSON.stringify({
          days: cells.length,
          width: Math.round(cells[0].getBoundingClientRect().width),
          scrollable: track.scrollWidth > track.clientWidth
        })
      })()
    JS

    assert_equal 35, metrics["days"]
    # Dividing the track evenly gave 8px per cell — too narrow for a two-digit
    # day, let alone a finger.
    assert_operator metrics["width"], :>=, 32, "a day cell must stay tappable"
    assert metrics["scrollable"], "the track scrolls rather than squeezing"
  end

  test "a short trip's days still fill the track rather than clumping left" do
    open_map     # the fixture trip is 8 days

    slack = page.evaluate_script(<<~JS)
      (() => {
        const cells = [...document.querySelectorAll(".map-day")]
        const track = document.querySelector(".strip-track").getBoundingClientRect()
        const last = cells[cells.length - 1].getBoundingClientRect()
        return Math.round(track.right - last.right)
      })()
    JS
    assert_operator slack, :<=, 4, "the cells should still share the whole width"
  end
  test "picking a range does not accuse you of emptying the map mid-selection" do
    open_map

    # Aug 7 has nothing on it, but it is only the first half of "Aug 7 to Aug 8".
    # Announcing the empty result here reads as a refusal of something you are
    # still in the middle of doing.
    find(".map-day[data-index='6']").click
    assert_text "Aug 7"
    assert_no_selector ".map-empty", visible: true
    assert_no_selector ".map-veil", visible: true

    find(".map-day[data-index='7']").click
    assert_text "Aug 7 – Aug 8"
    assert_no_selector ".map-empty", visible: true
  end

  test "but it does say so once you have clearly stopped" do
    open_map
    find(".map-day[data-index='6']").click
    assert_text "Aug 7"

    # Left alone, the card arrives — the information is right, only its timing
    # was wrong.
    assert_selector ".map-empty", visible: true, wait: 5
    assert_text "Nothing in this range"
  end

  test "an empty result vanishes the instant it stops being true" do
    open_map
    find(".map-day[data-index='6']").click
    assert_selector ".map-empty", visible: true, wait: 5

    click_button "Show the whole trip"
    assert_no_selector ".map-empty", visible: true
  end
end
