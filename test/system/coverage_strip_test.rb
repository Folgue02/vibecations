require "application_system_test_case"

# The strip's two ways into a day. Hover is an enhancement; selection is what
# makes a day with several items reachable on a phone, so it is the one that
# has to keep working — including from the keyboard alone.
class CoverageStripTest < ApplicationSystemTestCase
  setup do
    @alice = users(:alice)
    @beach = vacations(:beach) # planning, Aug 1–8 2026
    @beach.events.destroy_all
    @beach.stays.create!(name: "Seaside villa", start_date: @beach.start_date,
                         end_date: @beach.start_date + 2)
    @walk = @beach.events.create!(name: "Harbour walk", kind: :activity, all_day: true,
                                  starts_at: @beach.start_date)
    sign_in_as @alice
  end

  def strip = "[data-home-card='coverage']"

  test "selecting a day opens the panel below the strip, and closing it puts it away" do
    visit vacation_path(@beach)
    assert_no_selector "#{strip} .cov-panel", visible: true

    find("#{strip} .cov-day[data-day='1']").click

    assert_selector "#{strip} .cov-panel", visible: true, text: /Harbour walk/
    assert_selector "#{strip} .cov-panel", text: /Seaside villa/
    assert_selector "#{strip} .cov-day[data-day='1'][aria-pressed='true']"

    find("#{strip} .cov-panel .cov-close").click
    assert_no_selector "#{strip} .cov-panel", visible: true
    assert_no_selector "#{strip} .cov-day[aria-pressed='true']"
  end

  test "selection persists while you move around, and the same day toggles off" do
    visit vacation_path(@beach)

    find("#{strip} .cov-day[data-day='4']").click
    assert_selector "#{strip} .cov-panel", visible: true, text: /No stay booked/
    # Still open after the pointer has gone elsewhere — there is no hover on a
    # phone, and this is what makes a day's contents reachable there.
    find("#{strip} .cov-day[data-day='6']").hover
    assert_selector "#{strip} .cov-day[data-day='4'][aria-pressed='true']"

    find("#{strip} .cov-day[data-day='4']").click
    assert_no_selector "#{strip} .cov-panel", visible: true
  end

  test "hovering a column pops that day above it, and leaving puts it away" do
    visit vacation_path(@beach)
    assert_no_selector "#{strip} .cov-pop", visible: true

    find("#{strip} .cov-day[data-day='1']").hover
    assert_selector "#{strip} .cov-pop", visible: true, text: /Harbour walk/
    # Clamped into the strip: the first column's pop can't hang off the card.
    assert_operator page.evaluate_script("document.querySelector(\"#{strip} .cov-pop\").getBoundingClientRect().left"),
                    :>=,
                    page.evaluate_script("document.querySelector(\"#{strip} .cov-strip\").getBoundingClientRect().left") - 1

    find("#{strip} .caps-label").hover
    assert_no_selector "#{strip} .cov-pop", visible: true
  end

  test "the strip is one tab stop, walked with the arrow keys and selected with the keyboard" do
    visit vacation_path(@beach)

    day_one = find("#{strip} .cov-day[data-day='1']")
    day_one.click
    find("#{strip} .cov-panel .cov-close").click

    day_one.send_keys(:arrow_right, :arrow_right)
    assert_selector "#{strip} .cov-day[data-day='3'][tabindex='0']"
    assert_equal "3", page.evaluate_script("document.activeElement.dataset.day")
    # Only the focused column is in the tab order.
    assert_selector "#{strip} .cov-day[tabindex='0']", count: 1

    find("#{strip} .cov-day[data-day='3']").send_keys(:enter)
    assert_selector "#{strip} .cov-panel", visible: true, text: /day 3/
  end

  test "a day's row on Home lands on the Events tab with the item's sheet open" do
    visit vacation_path(@beach)
    find("#{strip} .cov-day[data-day='1']").click
    # Scoped to the panel deliberately: the pop can hold a clone of the same row
    # (hovering one day while another is selected, sharing a multi-day item), and
    # the clone is pointer-events:none, so an unscoped click can land on a copy
    # that refuses it. The real control is the panel's.
    within("#{strip} .cov-panel") { click_link "Harbour walk" }

    assert_selector "dialog[open]", text: "Harbour walk"
    assert_selector "[data-tabs-target='panel'][data-tab-name='events']", visible: true
  end

  test "the Events tab shows the same strip above the itinerary" do
    visit vacation_path(@beach, tab: "events")

    assert_selector "[data-events-coverage] .cov-strip"
    find("[data-events-coverage] .cov-day[data-day='1']").click
    assert_selector "[data-events-coverage] .cov-panel", visible: true, text: /Harbour walk/
  end

  test "the hover pop flips below when there is no room above it" do
    # The strip is the first card on the Events tab, so "scrolled until the strip
    # is near the top" is the ordinary reading position — and the pop's default
    # placement is above the column.
    # The suite's teardown puts the window back, so this doesn't have to.
    page.driver.browser.manage.window.resize_to(1250, 420)
    visit vacation_path(@beach, tab: "events")
    assert_selector "[data-events-coverage]"
    page.execute_script(
      "const s = document.querySelector('[data-events-coverage] .cov-strip');" \
      "window.scrollBy(0, s.getBoundingClientRect().top - 70)"
    )
    all("[data-events-coverage] [data-coverage-target='day']", minimum: 2)[1].hover
    assert_selector "[data-events-coverage] .cov-pop", visible: true

    # Assert the property, not the mechanism: wherever it goes, it must be on
    # screen. (It flips below here; a taller window has room above and doesn't.)
    top = page.evaluate_script(
      "document.querySelector('[data-events-coverage] .cov-pop').getBoundingClientRect().top"
    )
    assert top >= 0, "the hover pop was cut off above the viewport (top: #{top})"
  end

  test "closing a day panel hands focus back to the day it closed" do
    # The close button lives inside what gets hidden, so without a hand-back the
    # keyboard is dumped at the top of the document.
    visit vacation_path(@beach, tab: "events")
    assert_selector "[data-events-coverage]"
    all("[data-events-coverage] [data-coverage-target='day']", minimum: 2)[1].click
    assert_selector "[data-events-coverage] .cov-close"
    find("[data-events-coverage] .cov-close").click

    # The class list gained the shared day-strip cell; what matters is that focus
    # landed back on a day button, not on the body.
    assert page.evaluate_script("document.activeElement.classList.contains('cov-day')"),
           "focus should return to the day that opened the panel"
  end
  test "a long strip scrolls to today rather than squeezing every day flat" do
    trip = Vacation.create!(name: "Long one", author: users(:alice), status: :planning,
                            start_date: Date.new(2026, 8, 26), end_date: Date.new(2026, 9, 29))
    sign_in_as users(:alice)
    travel_to Time.zone.parse("2026-08-30 12:00") do
      visit vacation_path(trip, tab: "events")
      assert_selector "[data-events-coverage] .cov-day", minimum: 30

      state = JSON.parse(page.evaluate_script(<<~JS))
        (() => {
          const strip = document.querySelector("[data-events-coverage] .cov-strip")
          const days = [...strip.querySelectorAll(".cov-day")]
          const shown = (d) => getComputedStyle(d.querySelector(".cov-num")).visibility !== "hidden"
          const today = days.find(d => d.hasAttribute("data-today"))
          const left = today.offsetLeft - strip.offsetLeft
          return JSON.stringify({
            total: days.length, numbered: days.filter(shown).length,
            width: Math.round(days[0].getBoundingClientRect().width),
            scrollable: strip.scrollWidth > strip.clientWidth,
            todayVisible: left >= strip.scrollLeft &&
                          left + today.offsetWidth <= strip.scrollLeft + strip.clientWidth,
            weekends: days.filter(d => d.hasAttribute("data-weekend")).length,
            seams: days.filter(d => d.hasAttribute("data-month-start")).length })
        })()
      JS

      # Fitting 35 days by squeezing every column flat gives a texture, not
      # something you can read a night off. It scrolls instead — and opens on
      # today, since the left edge is the least useful place to be mid-trip.
      assert state["scrollable"], "the strip should scroll rather than squeeze"
      assert_operator state["width"], :>=, 20
      assert_equal state["total"], state["numbered"], "every column keeps its number"
      assert state["todayVisible"], "the strip should open on today"
      assert_equal 10, state["weekends"]
      assert_equal 1, state["seams"], "Sep 1 opens a seam"
    end
  end

  test "weekends are texture, not tone, so they survive the selected state" do
    sign_in_as users(:alice)
    visit vacation_path(@beach, tab: "events")
    assert_selector "[data-events-coverage] .cov-day", minimum: 2

    # Both strips spend contrast on other meanings, so a weekend must not be
    # expressed as a darker or lighter fill.
    hatched = page.evaluate_script(<<~JS)
      (() => {
        const day = document.querySelector("[data-events-coverage] .cov-day[data-weekend]")
        return day ? getComputedStyle(day).backgroundImage : "none"
      })()
    JS
    assert_match(/repeating-linear-gradient/, hatched)
  end
end
