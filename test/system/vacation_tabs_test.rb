require "application_system_test_case"

class VacationTabsTest < ApplicationSystemTestCase
  setup do
    @alice = users(:alice)
    @beach = vacations(:beach)
    sign_in_as @alice
  end

  test "opening a trip lands on Home, which is the only tab that shows the hero" do
    visit vacation_path(@beach)

    assert_selector "[data-tabs-target='panel'][data-tab-name='home']", visible: true
    assert_selector ".trip-hero", visible: true
    assert_no_selector "[data-tabs-target='panel'][data-tab-name='events']", visible: true
    # Home is reached through the trip block / trip bar, never a nav row or a
    # bottom-bar slot.
    assert_no_selector "nav .section-link", text: "Home"
    assert_no_selector ".bottom-tab", text: "Home", visible: :all
  end

  test "clicking a tab switches the visible panel and drops the hero" do
    visit vacation_path(@beach)

    click_button "Stays"
    assert_selector "[data-tabs-target='panel'][data-tab-name='stays']", visible: true
    assert_no_selector "[data-tabs-target='panel'][data-tab-name='home']", visible: true
    assert_no_selector ".trip-hero", visible: true

    click_button "Events"
    assert_selector "[data-tabs-target='panel'][data-tab-name='events']", visible: true
    assert_no_selector "[data-tabs-target='panel'][data-tab-name='stays']", visible: true
  end

  # Home's cards are real ?tab= links, so a copied URL and a middle click both
  # work — but a plain click is taken by the tabs controller and switches panel
  # in place, with no round trip and no hero reload.
  test "a Home card opens its tab without leaving the page" do
    visit vacation_path(@beach)
    page.execute_script("window.__stayedPut = true")

    find("[data-home-card='money']").click

    assert_selector "[data-tabs-target='panel'][data-tab-name='finances']", visible: true
    assert_no_selector "[data-tabs-target='panel'][data-tab-name='home']", visible: true
    assert page.evaluate_script("window.__stayedPut === true"), "the card navigated instead of switching"
    assert_includes page.current_url, "tab=finances"
  end

  test "the sidebar trip block links back to Home and marks itself active there" do
    visit vacation_path(@beach)
    assert_selector ".trip-block.tab-active", text: @beach.name

    click_button "Travel"
    assert_no_selector ".trip-block.tab-active"

    find(".trip-block").click
    assert_selector "[data-tabs-target='panel'][data-tab-name='home']", visible: true
    assert_selector ".trip-block.tab-active"
    assert_equal "home", URI.parse(page.current_url).fragment
  end

  test "the mobile trip bar names the trip on every tab but Home" do
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride",
                                    width: 390, height: 850, deviceScaleFactor: 2, mobile: true)
    visit vacation_path(@beach)
    assert_no_selector ".trip-bar", visible: true # Home has the hero instead

    click_button "Stays"
    assert_selector ".trip-bar .trip-id-name", text: @beach.name
    assert_selector ".trip-bar", text: "Home"

    find(".trip-bar-pill").click
    assert_selector ".trip-hero", visible: true
    assert_no_selector ".trip-bar", visible: true
  ensure
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
  end

  test "a deep link to a tab or an item lands on that tab, not on Home" do
    visit vacation_path(@beach, anchor: "stays")
    assert_selector "[data-tabs-target='panel'][data-tab-name='stays']", visible: true
    assert_no_selector "[data-tabs-target='panel'][data-tab-name='home']", visible: true

    event = @beach.events.create!(name: "Colosseum", kind: :activity,
                                  starts_at: Time.zone.local(2026, 8, 2, 10))
    visit event_path(event)
    assert_selector "dialog[open]", text: "Colosseum"
    assert_selector "[data-tabs-target='panel'][data-tab-name='events']", visible: true
    assert_no_selector "[data-tabs-target='panel'][data-tab-name='home']", visible: true
  end

  # The Now timeline and the Summary grid moved onto Home as per-phase cards, so
  # no phase adds a nav row of its own any more — the sections are the same five
  # in every phase but preplan.
  test "no phase adds a tab of its own" do
    %i[planning on_course finished].each do |phase|
      @beach.update!(status: phase)
      visit vacation_path(@beach)
      assert_no_button "Now"
      assert_no_button "Summary"
      assert_button "Events"
    end
  end

  test "the author can start the trip early before its start date" do
    @beach.update!(start_date: Date.current + 5, end_date: nil, status: :planning)
    visit vacation_path(@beach)

    assert_text "This trip hasn't started yet"
    click_button "Start early"

    assert_text "is now on course"
    assert @beach.reload.on_course?
  end

  # Repro A: a modal save adopts the tab's URL, so the *next* plain redirect is a
  # different URL and full-renders. Before the tab moved into ?tab=, that second
  # write dumped you back on Home.
  test "a modal save and then a plain delete both stay on Events" do
    event = @beach.events.create!(name: "Colosseum", kind: :activity,
                                  starts_at: Time.zone.local(2026, 8, 2, 10))
    other = @beach.events.create!(name: "Forum", kind: :activity,
                                  starts_at: Time.zone.local(2026, 8, 2, 14))
    visit vacation_path(@beach)
    click_button "Events"

    within("##{dom_id(event)}") { click_link "Edit" }
    within("dialog[open]") do
      fill_in "Name", with: "Colosseum tour"
      find("button[type=submit]").click
    end
    assert_text "Colosseum tour"
    assert_selector "[data-tabs-target='panel'][data-tab-name='events']", visible: true

    accept_confirm { within("##{dom_id(other)}") { click_button "Remove" } }
    assert_selector ".toast", text: "Event removed", visible: :all
    assert_selector "[data-tabs-target='panel'][data-tab-name='events']", visible: true
    assert_no_selector "[data-tabs-target='panel'][data-tab-name='home']", visible: true
  end

  # Repro B: the same write reached by a deep link rather than by clicking the
  # tab. The fragment is on Turbo's location, so the redirect is a fresh URL.
  test "voting from a deep-linked Dates tab stays on Dates" do
    trip = @alice.vacations.create!(name: "Someday", status: :preplan)
    bob = users(:bob)
    trip.memberships.create!(user: bob, role: :tourist, status: :accepted)
    trip.date_proposals.create!(proposed_by: bob, start_date: Date.new(2026, 9, 1),
                                end_date: Date.new(2026, 9, 7))

    visit vacation_path(trip, anchor: "dates")
    assert_selector "[data-tabs-target='panel'][data-tab-name='dates']", visible: true

    find("button[title='Vote for these dates']").click
    assert_selector "button[title='Remove your vote']", text: "1"
    assert_selector "[data-tabs-target='panel'][data-tab-name='dates']", visible: true
    assert_no_selector "[data-tabs-target='panel'][data-tab-name='home']", visible: true
  end

  test "a modified click on the trip block is left to the browser" do
    visit vacation_path(@beach)
    click_button "Travel"

    # Selenium's modifier-click doesn't actually deliver metaKey to the page, so
    # the click is synthesised. dispatchEvent returns false when a listener
    # called preventDefault, which is exactly the question here.
    swallowed = ->(modified) do
      page.evaluate_script(<<~JS)
        !document.querySelector(".trip-block").dispatchEvent(
          new MouseEvent("click", { bubbles: true, cancelable: true, metaKey: #{modified} }))
      JS
    end

    assert_equal false, swallowed.call(true),
                 "a cmd-click must reach the browser so Home can open in a new tab"
    assert_no_selector "[data-tabs-target='panel'][data-tab-name='home']", visible: true

    assert_equal true, swallowed.call(false) # a plain click is ours
    assert_selector "[data-tabs-target='panel'][data-tab-name='home']", visible: true
  end

  # A membership write is made from the desktop rail or the mobile panel, and
  # the panel is `lg:hidden` — so naming `tab=members` would land desktop on a
  # blank column. The redirect goes back where it came from instead.
  test "a membership write from the desktop rail leaves the reader on a rendered page" do
    page.driver.browser.manage.window.resize_to(1250, 950)
    visit vacation_path(@beach)
    click_button "Events"

    within(".members-rail") { find("button[aria-label^='Actions for']").click }
    accept_confirm { within("dialog[open]") { click_button "Remove from trip" } }

    assert_selector ".toast", text: "Member removed", visible: :all
    assert_operator main_column_text_length, :>, 0,
                    "the trip's main column must not be blank after a membership write"
    assert_selector "[data-tabs-target='panel'][data-tab-name='events']", visible: true
  end

  test "a bookmarked members tab doesn't leave desktop blank" do
    page.driver.browser.manage.window.resize_to(1250, 950)
    visit vacation_path(@beach, tab: "members")

    # The panel exists but is display:none above lg, so the controller heals to Home.
    assert_operator main_column_text_length, :>, 0
    assert_selector "[data-tabs-target='panel'][data-tab-name='home']", visible: true
  end

  test "a tab that doesn't exist in this phase lands on Home" do
    visit vacation_path(@beach, tab: "summary") # beach is in planning
    assert_selector "[data-tabs-target='panel'][data-tab-name='home']", visible: true
    assert_selector ".trip-hero", visible: true
  end

  private

  # The panels' own column — `main` also holds the sidebar and the members rail,
  # so measuring that would report text even when the reader sees nothing.
  def main_column_text_length
    page.evaluate_script("document.querySelector('.trip-main').innerText.trim().length")
  end

  test "widening past the members breakpoint does not leave a blank column" do
    # The Members panel is lg:hidden (desktop shows the rail instead), so a
    # tablet rotated from portrait to landscape while on it would otherwise be
    # left looking at nothing. The server can't answer a viewport question, so
    # the fallback has to re-run on resize as well as on load.
    sign_in_as users(:alice)
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride",
      width: 390, height: 850, deviceScaleFactor: 2, mobile: true)
    visit vacation_path(vacations(:beach), tab: "members")
    assert_selector "[data-tab-name='members']"

    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
    page.driver.browser.manage.window.resize_to(1250, 950)

    # Wait for the column to have content rather than sampling it once: the heal
    # runs on a resize event, so a bare evaluate_script can land in the frame
    # after the panel is un-hidden but before it has laid out, and read "".
    # `text:` is a waiting matcher; innerText is not.
    assert_selector "[data-tab-name='home']", visible: true
    assert_selector ".trip-main", text: /\S/ # blank column = the heal didn't run
  end

  # ---- The members rail --------------------------------------------------

  # The rail used to fold away behind a handle, and the choice was remembered in
  # localStorage. The controller and the CSS that read it are gone; a browser
  # that still holds the old "closed" value must therefore see the rail, not an
  # invisible column with no way back.
  test "a stale folded-away preference cannot hide the members rail" do
    page.driver.browser.manage.window.resize_to(1250, 950)
    visit vacation_path(@beach)
    page.execute_script("localStorage.setItem('vibecations:members-rail', 'closed')")
    visit vacation_path(@beach)

    assert_selector ".members-rail", visible: true
    assert_selector ".members-rail h2", text: "Members"
    assert_no_selector "[aria-label='Show members']", visible: :all
    assert_no_selector "[aria-label='Hide members']", visible: :all
    assert_operator page.evaluate_script("document.querySelector('.members-rail').getBoundingClientRect().width"),
                    :>, 200, "the rail must keep its column"
  ensure
    page.execute_script("localStorage.removeItem('vibecations:members-rail')")
    page.driver.browser.manage.window.resize_to(1400, 1400)
  end

  test "a rail row reaches the person's profile, and its actions menu still opens" do
    page.driver.browser.manage.window.resize_to(1250, 950)
    visit vacation_path(@beach)

    row = find(".members-rail li", text: users(:bob).display_name)
    # One link across the person's side of the row — avatar and name together,
    # the friends page's treatment.
    assert_equal 1, row.all("a[href='#{user_path(users(:bob))}']", minimum: 0).size
    within(row) { find("button[aria-label^='Actions for']").click }
    assert_selector "dialog[open]", text: "View profile"
    within("dialog[open]") { find("button[aria-label='Close']").click }

    within(row) { find("a[href='#{user_path(users(:bob))}']").click }
    assert_selector "h1", text: users(:bob).public_name
  ensure
    page.driver.browser.manage.window.resize_to(1400, 1400)
  end

  test "Back from a page opened after a tab switch returns to the trip, not past it" do
    # Regression: the tab switch rewrote the URL with a raw history.replaceState,
    # which Turbo Drive never saw. Its idea of the current location went stale, so
    # Back restored the trip's URL while leaving the previous page on screen — and
    # a second Back skipped the trip entirely.
    beach = vacations(:beach)
    beach.update!(status: :planning, start_date: Date.current - 1, end_date: Date.current + 6)
    beach.travel_plans.create!(user: users(:bob), arrival_on: Date.current, arrival_time: "14:20")
    beach.update!(status: :on_course)
    sign_in_as users(:alice)

    visit vacations_path
    click_link "Beach trip"
    click_link "Travel"
    assert_selector "[data-tab-name='travel'][data-tabs-target='panel']", visible: true
    within("[data-tab-name='travel'][data-tabs-target='panel']") { click_link "bob@example.com" }
    assert_current_path user_path(users(:bob))

    page.go_back
    assert_current_path vacation_path(beach, tab: "travel"), ignore_query: false
    assert_selector ".trip-grid"                                        # the trip, not the profile
    assert_selector "[data-tab-name='travel'][data-tabs-target='panel']", visible: true

    page.go_back
    assert_current_path vacations_path
  end
end
