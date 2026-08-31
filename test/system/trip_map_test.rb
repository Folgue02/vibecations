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
    # Two things the map physically cannot draw — the reason the list exists.
    @unpinned_event = @vacation.events.create!(name: "Dinner somewhere", kind: :activity,
      status: :confirmed, starts_at: (@vacation.start_date + 1).to_time + 20.hours,
      created_by: @vacation.author)
    @unpinned_stay = @vacation.stays.create!(name: "Unpinned hostel", price: 90,
      start_date: @vacation.start_date, end_date: @vacation.start_date + 2,
      created_by: @vacation.author)
    sign_in_as users(:alice)
  end

  def open_list
    open_map
    find(".map-list-toggle").click
    assert_selector ".map-list", visible: true
  end

  def counts
    all("[data-map-filter-target='count']").map(&:text)
  end

  def open_map
    visit vacation_path(@vacation, tab: "map")
    assert_selector ".map-canvas", visible: true
  end

  # The map fits its markers once the container has a real size, so the zoom is
  # still moving for a moment after the panel appears. Anything measuring zoom or
  # pan has to let that land first or it races the fit.
  def settled_map
    open_map
    previous = nil
    10.times do
      current = page.evaluate_script("document.querySelector('.map-canvas').dataset.zoom")
      break if current == previous && !current.nil?

      previous = current
      sleep 0.3
    end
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

  test "an empty result is reported by the counts, not by an interruption" do
    open_map
    MapsHelper::MAP_GROUPS.each { |g| find(".map-type[data-group='#{g[:key]}']").click }

    # No card and no veil: the chips read zero and the scrubber says 0 pins,
    # which is where the reader is already looking.
    assert_no_selector ".map-empty", visible: true
    assert_no_selector ".map-veil", visible: true
    assert_equal [ "1", "1", "1", "0" ], counts, "the counts still say what is in range"
    assert_text "0 pins"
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
  test "picking a range never interrupts you mid-selection" do
    open_map

    # Aug 7 has nothing on it, but it is only the first half of "Aug 7 to Aug 8".
    # A card here would report on the very thing it was interrupting.
    find(".map-day[data-index='6']").click
    assert_text "Aug 7"
    assert_text "0 pins"
    assert_no_selector ".map-empty", visible: true

    find(".map-day[data-index='7']").click
    assert_text "Aug 7 – Aug 8"
    assert_no_selector ".map-empty", visible: true
  end
  test "the list is the receipt for the filter, and shows what the map is showing" do
    open_list

    assert_selector ".map-row[data-map-filter-target='row']:not([hidden])", count: 3
    # .caps-label uppercases it in CSS, which is what Capybara sees.
    assert_equal "SHOWING 3", find("[data-map-filter-target='listCount']").text
    assert_text "Lisbon"
    assert_text "Alfama Apartment"
  end

  test "the list admits what the map has nowhere to draw" do
    open_list

    # Silently dropping these is how a filter stops being trusted.
    assert_text "in range have no location"
    nowhere = find("[data-map-filter-target='nowhereText']").text
    assert_match(/\A\d+ in range have no location\z/, nowhere)
    assert_operator nowhere.to_i, :>=, 2
  end

  test "rows answer to the type filter exactly as pins do" do
    open_list
    assert_text "Alfama Apartment"

    find(".map-type[data-group='stay']").click
    assert_no_text "Alfama Apartment"
    assert_text "Lisbon"   # the other types are untouched
  end

  test "the no-location count moves with the range" do
    open_list
    before = find("[data-map-filter-target='nowhereText']").text.to_i

    # Aug 6 is past both unpinned items, so they leave the count with everything
    # else — the line is part of the filter, not a footnote beside it.
    find(".map-day[data-index='5']").click
    assert_text "Aug 6"
    assert_operator page.evaluate_script(
      "document.querySelector('[data-map-filter-target=nowhere]').hidden ? 0 : 1"), :<=, 1
    after = page.evaluate_script("document.querySelector('[data-map-filter-target=nowhereText]').textContent")
    assert_operator after.to_i, :<, before
  end

  test "a row is a way back to its pin" do
    open_list
    find(".map-row[data-map-filter-target='row']", text: "Lisbon").click

    # The popup naming it is what says "this one" — the row answered "where is
    # that" without a hunt across the map.
    assert_selector ".leaflet-popup", visible: true
    within(".leaflet-popup") { assert_text "Lisbon" }
  end

  test "the list starts closed — the map is what you came for" do
    open_map

    assert_no_selector ".map-list", visible: true
    toggle = find(".map-list-toggle")
    # "In range", not "here": the count includes things the map has nowhere to
    # draw, and calling those "here" contradicts the row that admits them.
    assert_match(/\AShow what's in range · \d+\z/, toggle.text)
    assert_equal "false", toggle["aria-expanded"]

    toggle.click
    assert_selector ".map-list", visible: true
    assert_equal "true", find(".map-list-toggle", visible: :all)["aria-expanded"]
  end

  test "nothing to offer is not an offer" do
    open_map
    MapsHelper::MAP_GROUPS.each { |g| find(".map-type[data-group='#{g[:key]}']").click }

    # With the filter catching nothing there is no list worth opening, so the
    # chip steps aside rather than promising a panel with a bare header in it.
    assert_no_selector ".map-list-toggle", visible: true

    # Bringing one type back gives it something to offer again. Two, not one:
    # the unpinned hostel is a stay too, and "in range" counts what the map
    # cannot draw as well as what it can.
    find(".map-type[data-group='stay']").click
    assert_selector ".map-list-toggle", visible: true, text: "Show what's in range · 2"
  end

  test "a list you opened stays open, and says why it is bare" do
    open_list
    assert_text "Alfama Apartment"

    MapsHelper::MAP_GROUPS.each { |g| find(".map-type[data-group='#{g[:key]}']").click }

    # Closing it for them would be rude; leaving it silently empty would be
    # confusing. It says so inside the panel they asked for.
    assert_selector ".map-list", visible: true
    assert_text "Nothing overlaps the days you've selected."
    assert_no_selector ".map-empty", visible: true, wait: 1
  end
  # Everything below reads the *trip* map specifically: every event and stay card
  # carries its own directions map, so an unscoped selector picks up theirs.
  def pane_offset
    page.evaluate_script("document.querySelector('.map-canvas .leaflet-map-pane').style.transform")
  end

  def pane_y
    Integer(pane_offset[/translate3d\(.*?px,\s*(-?\d+)px/, 1])
  end

  # The map's own answer, not a guess from a tile URL: Leaflet keeps tiles from
  # the previous level around while it settles.
  def map_zoom
    Float(page.evaluate_script("document.querySelector('.map-canvas').dataset.zoom"))
  end

  def wheel(deltaY:, ctrl: false)
    page.execute_script(<<~JS)
      document.querySelector(".map-canvas").dispatchEvent(new WheelEvent("wheel", {
        deltaY: #{deltaY}, ctrlKey: #{ctrl}, bubbles: true, cancelable: true,
        clientX: 600, clientY: 400
      }))
    JS
    sleep 0.5
  end

  test "two fingers move the map, they do not zoom it" do
    settled_map
    before_zoom = map_zoom
    before_y = pane_y

    # Leaflet's own scrollWheelZoom maps *any* wheel event to zoom, which on a
    # trackpad leaves you unable to pan at all without click-dragging.
    wheel(deltaY: 120)

    assert_equal before_y - 120, pane_y, "two fingers should move the map"
    assert_equal before_zoom, map_zoom, "scrolling must not change the zoom"
  end

  test "pinching zooms, because the browser tells it apart with ctrlKey" do
    settled_map
    before = map_zoom

    # A trackpad pinch arrives as a wheel event with ctrlKey set — the one flag
    # that separates the two gestures. (Nothing here asserts *where* it zoomed
    # from: Leaflet resets the map pane to the origin after a zoom, so the pane's
    # offset says nothing about it.)
    # The apply is throttled to an animation frame and the map settles onto a
    # whole level ~250ms after the gesture stops, so both reads have to wait for
    # it — mid-gesture the zoom is deliberately fractional.
    wheel(deltaY: -240, ctrl: true)
    sleep 0.5
    assert_operator map_zoom, :>, before

    wheel(deltaY: 240, ctrl: true)
    sleep 0.5
    assert_equal before, map_zoom, "and back out again"
  end

  test "the floating controls are opaque over the tiles" do
    open_map

    # --surface is itself translucent in this app (frosted glass over the page),
    # so a control that merely uses it reads as part of the map.
    # An opaque colour computes as rgb(); anything see-through comes back rgba().
    background = page.evaluate_script(
      "getComputedStyle(document.querySelector('.map-types')).backgroundColor"
    )
    assert_match(/\Argb\(/, background, "floating controls should not be see-through")
  end

  test "the list chip keeps clear of the zoom control" do
    open_map

    overlap = page.evaluate_script(<<~JS)
      (() => {
        const box = (s) => document.querySelector(s).getBoundingClientRect()
        const a = box(".map-list-toggle"), b = box(".map-canvas .leaflet-control-zoom")
        return !(a.right <= b.left || a.left >= b.right || a.bottom <= b.top || a.top >= b.bottom)
      })()
    JS
    assert_not overlap, "the chip and the zoom buttons must not sit on each other"
  end
  # Presets need a trip that is actually running; the fixture's is in the past.
  # The setup's content sits on the old dates, so move something into the new
  # range too — otherwise the filter catches nothing and the list chip correctly
  # hides itself.
  def running_trip!
    @vacation.update!(start_date: Date.current - 2, end_date: Date.current + 5)
    @vacation.stays.create!(name: "Riverside Rooms", start_date: Date.current - 1,
                            end_date: Date.current + 2, created_by: @vacation.author,
                            address: "Cais do Sodré", latitude: 38.7057, longitude: -9.1447,
                            price: 300)
  end

  def preset(name)
    find(".map-preset[data-preset='#{name}']")
  end

  test "the presets are shortcuts to ranges the cells can already express" do
    running_trip!
    settled_map

    assert_equal "true", preset("whole")["aria-pressed"]

    preset("today").click
    assert_text Date.current.strftime("%b %-d")
    assert_equal "true", preset("today")["aria-pressed"]
    assert_equal "false", preset("whole")["aria-pressed"]

    preset("today-tomorrow").click
    assert_text "#{Date.current.strftime('%b %-d')} – #{Date.current.next_day.strftime('%b %-d')}"
    assert_equal "true", preset("today-tomorrow")["aria-pressed"]

    preset("whole").click
    assert_text "Whole trip"
    assert_equal "true", preset("whole")["aria-pressed"]
  end

  test "picking the same range by hand lights the matching preset" do
    running_trip!
    settled_map

    # The chips describe the range, they don't own it — reaching a preset's range
    # with the cells has to light it, or the two controls disagree.
    today_cell = find(".map-day[data-today]")
    today_cell.click
    assert_equal "true", preset("today")["aria-pressed"]
  end

  test "a trip that isn't running offers no Today" do
    @vacation.update!(start_date: Date.current + 30, end_date: Date.current + 37)
    open_map

    # A Today chip on a trip that starts next month is a control that does
    # nothing at all.
    assert_selector ".map-preset[data-preset='whole']", visible: true
    assert_no_selector ".map-preset[data-preset='today']", visible: true
    assert_no_selector ".map-preset[data-preset='today-tomorrow']", visible: true
  end

  test "on the last day, today + tomorrow would just be today" do
    @vacation.update!(start_date: Date.current - 5, end_date: Date.current)
    open_map

    assert_selector ".map-preset[data-preset='today']", visible: true
    assert_no_selector ".map-preset[data-preset='today-tomorrow']", visible: true
  end
  test "on a phone the floating controls stack instead of sitting on each other" do
    running_trip!
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride",
                                    width: 390, height: 850, deviceScaleFactor: 2, mobile: true)
    settled_map

    # The scrubber's height moves with the month rail and the preset row, so any
    # control positioned at a fixed offset above it breaks the next time we add a
    # line — which is exactly how the list chip ended up on top of it.
    assert_not overlapping?(".map-list-toggle", ".map-scrubber"),
               "the list chip must not sit on the scrubber"
    assert_not overlapping?(".map-scrubber", ".bottom-bar"),
               "the scrubber must clear the mobile tab bar"

    find(".map-list-toggle").click
    assert_selector ".map-list", visible: true
    assert_not overlapping?(".map-list", ".map-scrubber"),
               "the list must stack above the scrubber, not over it"
  end

  def overlapping?(one, other)
    page.evaluate_script(<<~JS)
      (() => {
        const box = (s) => { const e = document.querySelector(s); return e && !e.hidden ? e.getBoundingClientRect() : null }
        const a = box("#{one}"), b = box("#{other}")
        if (!a || !b) return false
        return !(a.right <= b.left || a.left >= b.right || a.bottom <= b.top || a.top >= b.bottom)
      })()
    JS
  end
  test "a trip with no end date has no days to scrub, and still filters by type" do
    open_ended = Vacation.create!(name: "Someday", author: users(:alice), status: :planning,
                                  start_date: Date.current + 60)
    open_ended.stays.create!(name: "Hotel", start_date: Date.current + 60,
                             end_date: Date.current + 62, created_by: users(:alice),
                             address: "Lisbon", latitude: 38.72, longitude: -9.14, price: 100)
    visit vacation_path(open_ended, tab: "map")
    assert_selector ".map-canvas", visible: true

    # No dated range means no day cells — the scrubber has nothing to draw. The
    # rest of the tab has to carry on regardless: everything is "in range".
    assert_no_selector ".map-scrubber"
    assert_selector ".map-canvas .leaflet-marker-icon", count: 1
    assert_selector ".map-list-toggle", text: "Show what's in range · 1"

    find(".map-type[data-group='stay']").click
    assert_selector ".map-canvas .leaflet-marker-icon", count: 0
  end

  # ---- Clustering ---------------------------------------------------------

  # A trip where a place, its stay and an activity share one address — the normal
  # case, not an edge case — plus one pin far away.
  def crowded_trip
    trip = Vacation.create!(name: "Crowded", author: users(:alice), status: :planning,
                            start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 8))
    here = { latitude: 38.7139, longitude: -9.1275 }
    place = trip.events.create!(name: "Alfama", kind: :place, status: :confirmed, all_day: true,
                                created_by: users(:alice), starts_at: trip.start_date,
                                ends_at: trip.start_date + 3, location: "Alfama", **here)
    trip.events.create!(name: "Live music", kind: :activity, status: :confirmed, parent: place,
                        starts_at: (trip.start_date + 1).to_time + 21.hours,
                        created_by: users(:alice), location: "Alfama", **here)
    trip.stays.create!(name: "Casa Alta", start_date: trip.start_date, end_date: trip.start_date + 3,
                       created_by: users(:alice), address: "Alfama", price: 600, **here)
    trip.events.create!(name: "Belem", kind: :activity, status: :confirmed,
                        starts_at: trip.start_date.to_time + 10.hours, created_by: users(:alice),
                        location: "Belem", latitude: 38.6916, longitude: -9.2160)
    trip
  end

  def map_state
    JSON.parse(page.evaluate_script(<<~JS))
      (() => {
        const discs = [...document.querySelectorAll(".map-canvas .map-cluster")]
        return JSON.stringify({
          clusters: discs.map(d => Number(d.textContent.trim())),
          pins: document.querySelectorAll(".map-canvas .map-pin").length,
          stackRows: document.querySelectorAll(".map-canvas .leaflet-popup .pin-row").length
        })
      })()
    JS
  end

  test "pins that land on each other become one disc with the count" do
    visit vacation_path(crowded_trip, tab: "map")
    assert_selector ".map-canvas", visible: true
    assert_selector ".map-canvas .map-cluster", wait: 5

    state = map_state
    assert_equal [ 3 ], state["clusters"], "the three at one address group"
    assert_equal 1, state["pins"], "Belem is on its own and stays a pin"
  end

  test "several things at one address open as one popup, since there is no apart" do
    visit vacation_path(crowded_trip, tab: "map")
    assert_selector ".map-canvas .map-cluster", wait: 5
    find(".map-canvas .map-cluster").click

    # Spidering identical coordinates would be theatre — they are the same point.
    # The bubble lists them instead: a count, then one row each.
    assert_selector ".map-canvas .leaflet-popup", wait: 5
    assert_equal 3, map_state["stackRows"]
    within(".map-canvas .leaflet-popup") do
      assert_text "Alfama"
      assert_text "Casa Alta"
    end
  end

  test "grouping is by screen distance, so zooming in separates them" do
    trip = crowded_trip
    # Two points ~250m apart: one blob at city zoom, two pins in the street.
    trip.events.create!(name: "Miradouro", kind: :activity, status: :confirmed,
                        starts_at: (trip.start_date + 2).to_time + 19.hours,
                        created_by: users(:alice), location: "Graça",
                        latitude: 38.7157, longitude: -9.1298)
    visit vacation_path(trip, tab: "map")
    assert_selector ".map-canvas .map-cluster", wait: 5

    # Zoom out and 250m stops being 250m on screen — Miradouro joins the address.
    3.times { find(".map-canvas .leaflet-control-zoom-out").click }
    sleep 1.0
    assert_equal [ 4 ], map_state["clusters"], "at city scale they are one blob"

    # Zoom back in and it separates again, because grouping asks the screen, not
    # the data. The three sharing an address never separate at any zoom, which is
    # exactly why zooming cannot replace spidering.
    6.times { find(".map-canvas .leaflet-control-zoom-in").click }
    sleep 1.2
    assert_equal [ 3 ], map_state["clusters"]
    assert_operator map_state["pins"], :>=, 1
  end

  test "hiding a type regroups what is left" do
    visit vacation_path(crowded_trip, tab: "map")
    assert_selector ".map-canvas .map-cluster", wait: 5
    assert_equal [ 3 ], map_state["clusters"]

    # Take the stay out and the address holds two, not three — a cluster is a
    # picture of what is shown, not of what exists.
    find(".map-type[data-group='stay']").click
    assert_selector ".map-canvas .map-cluster", wait: 5
    assert_equal [ 2 ], map_state["clusters"]
  end

  test "the list can reach a pin that is currently inside a cluster" do
    visit vacation_path(crowded_trip, tab: "map")
    assert_selector ".map-canvas .map-cluster", wait: 5
    find(".map-list-toggle").click
    assert_selector ".map-list", visible: true

    # A name in the list has to lead somewhere even when its pin is grouped away.
    find(".map-row[data-map-filter-target='row']", text: "Casa Alta").click
    assert_selector ".map-canvas .leaflet-popup", wait: 5
    within(".map-canvas .leaflet-popup") { assert_text "Casa Alta" }
  end
  # ---- The day's route ----------------------------------------------------

  # A day with three timed stops, plus a place and a stay that span it — spans
  # are not stops on a route.
  def trip_with_a_day
    trip = Vacation.create!(name: "Routed", author: users(:alice), status: :planning,
                            start_date: Date.new(2026, 8, 1), end_date: Date.new(2026, 8, 8))
    place = trip.events.create!(name: "Lisbon", kind: :place, status: :confirmed, all_day: true,
                                created_by: users(:alice), starts_at: trip.start_date,
                                ends_at: trip.start_date + 3, location: "Lisbon",
                                latitude: 38.7223, longitude: -9.1393)
    day = trip.start_date + 1
    [ [ "Belem", 38.6916, -9.2160, 10 ], [ "Market", 38.7067, -9.1459, 13 ],
      [ "Alfama", 38.7139, -9.1275, 17 ] ].each do |name, lat, lng, hour|
      trip.events.create!(name: name, kind: :activity, status: :confirmed, parent: place,
                          starts_at: day.to_time + hour.hours, created_by: users(:alice),
                          location: name, latitude: lat, longitude: lng)
    end
    trip.stays.create!(name: "Casa Alta", start_date: trip.start_date, end_date: trip.start_date + 3,
                       created_by: users(:alice), address: "Alfama", price: 600,
                       latitude: 38.7139, longitude: -9.1275)
    trip
  end

  def route_legs
    page.evaluate_script(<<~JS)
      (() => ({
        lines: document.querySelectorAll(".map-canvas .leaflet-overlay-pane path").length,
        labels: [...document.querySelectorAll(".map-canvas .map-leg")].map(e => e.textContent)
      }))()
    JS
  end

  test "a single day draws its route; a range does not" do
    visit vacation_path(trip_with_a_day, tab: "map")
    assert_selector ".map-canvas", visible: true
    assert_text "Whole trip"

    # A line across eight days is spaghetti and says nothing about any of them.
    assert_equal 0, route_legs["lines"]

    find(".map-day[data-index='1']").click
    assert_text "Aug 2"
    assert_equal 1, route_legs["lines"]
  end

  test "the route states each leg's distance, and judges none of it" do
    visit vacation_path(trip_with_a_day, tab: "map")
    assert_selector ".map-canvas", visible: true
    find(".map-day[data-index='1']").click
    assert_text "Aug 2"
    assert_selector ".map-canvas .map-leg", minimum: 1

    # Whether 6km before lunch is a problem depends on whether you're driving,
    # which the app cannot know — so it reports and does not warn.
    labels = route_legs["labels"]
    assert_equal 2, labels.size, "three stops make two legs"
    assert labels.all? { |l| l.match?(/\A[\d.]+ (m|km)\z/) }, labels.inspect
  end

  test "spans are not stops — a place and a stay are not somewhere you travel to" do
    trip = trip_with_a_day
    visit vacation_path(trip, tab: "map")
    assert_selector ".map-canvas", visible: true
    find(".map-day[data-index='1']").click
    assert_text "Aug 2"

    # The place and the stay both overlap this day, but you are *inside* them for
    # days — threading a line through them would draw a journey nobody makes.
    assert_equal 2, route_legs["labels"].size

    find(".map-type[data-group='activity']").click
    assert_equal 0, route_legs["lines"], "with the activities hidden there is no day to draw"
  end

  test "the right edge stacks: zoom, locate, then the list" do
    open_map
    pairs = [ [ ".map-canvas .leaflet-control-zoom", ".map-locate" ],
              [ ".map-locate", ".map-list-toggle" ] ]
    pairs.each { |a, b| assert_not overlapping?(a, b), "#{a} and #{b} sit on each other" }

    # With the rail open, the locate button has to stay reachable — a control the
    # list can cover is a control you cannot press when you need it.
    find(".map-list-toggle").click
    assert_selector ".map-list", visible: true
    assert_not overlapping?(".map-locate", ".map-list"), "the list must not cover locate"
  end

  test "locate puts you on the map, with the accuracy it actually has" do
    open_map
    browser = page.driver.browser
    browser.execute_cdp("Browser.grantPermissions",
                        origin: page.server_url, permissions: [ "geolocation" ])
    browser.execute_cdp("Emulation.setGeolocationOverride",
                        latitude: 38.7100, longitude: -9.1400, accuracy: 40)

    find(".map-locate").click

    # A bare dot would claim a precision a phone indoors does not have, so the
    # reading's own accuracy is drawn around it.
    assert_selector ".map-canvas .map-me", wait: 5
    assert_selector ".map-canvas .leaflet-overlay-pane path", minimum: 1
  end

  # The zoom buttons are the app's chrome, not Leaflet's grey box: same opaque
  # rounded pill as the other floating controls, and readable on every theme —
  # they are a *surface*, so a theme whose surfaces invert has to reach them.
  test "the zoom buttons are opaque and readable on a dark theme" do
    users(:alice).update!(theme: "sakura_night")
    open_map

    measured = page.evaluate_script(<<~JS)
      (() => {
        const zoom = document.querySelector(".map-canvas .leaflet-control-zoom a")
        const cs = getComputedStyle(zoom)
        return JSON.stringify({
          // Opaque: it sits on tiles, which are busy and coloured. The pink comes
          // from the surface gradient painted over an opaque base, so the test
          // asks about the base and the image separately.
          base: cs.backgroundColor,
          layered: cs.backgroundImage !== "none",
          glyph: cs.color,
          // A surface's text, not the page's — this theme inverts between them.
          onSurface: getComputedStyle(document.querySelector(".app-card")).color,
          onPage: getComputedStyle(document.body).color
        })
      })()
    JS
    measured = JSON.parse(measured)

    assert measured["base"].start_with?("rgb("), "opaque, because it sits on tiles"
    assert measured["layered"], "the surface tint is painted over that base"
    assert_equal measured["onSurface"], measured["glyph"],
                 "the + and - take the surface's text colour, not the page's"
    assert_not_equal measured["onPage"], measured["glyph"]
  end
end
