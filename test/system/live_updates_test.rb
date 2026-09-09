require "application_system_test_case"

# Planning happens with several people in the page at once. What one of them adds
# has to arrive in the others' browsers, and arrive *quietly* — nothing may jump,
# reload, re-fetch a map tile, or eat what someone is typing.
class LiveUpdatesTest < ApplicationSystemTestCase
  # The broadcast goes out from a job, and this environment queues jobs rather
  # than running them, so the tests run it themselves.
  include ActiveJob::TestHelper

  setup do
    @beach = vacations(:beach) # Aug 1–8, author alice, guide bob
    sign_in_as users(:bob)
  end

  # Wait for the *subscription*, not just the markup: a broadcast sent before
  # Turbo has stamped `connected` on the stream source never arrives (see
  # UI_PATTERNS Gotchas).
  def open_trip(tab)
    visit vacation_path(@beach, tab: tab)
    assert_selector "turbo-cable-stream-source[connected]", visible: :all, wait: 5
  end

  # The whole point: bob is reading, alice adds something, bob sees it.
  test "an activity someone else adds appears without a reload" do
    open_trip("events")
    assert_no_text "Rooftop bar"

    add_activity("Rooftop bar")

    assert_text "Rooftop bar", wait: 5
  end

  test "the open tab and the scroll position survive the update" do
    open_trip("stays")
    assert_selector "[data-tabs-target='panel'][data-tab-name='stays']:not([hidden])"

    add_activity("Rooftop bar")
    # It lands in the Events panel, which is rendered but hidden while Stays is open.
    assert_selector "[data-tab-name='events'] .app-card", text: "Rooftop bar", visible: :all, wait: 5

    # Still on Stays — the refresh re-fetched the URL the reader was on, and the
    # tabs controller reads ?tab= back off it.
    assert_selector "[data-tabs-target='panel'][data-tab-name='stays']:not([hidden])"
    assert_no_selector "[data-tabs-target='panel'][data-tab-name='events']:not([hidden])"
  end

  # Re-creating a Leaflet map re-fetches its tiles, and tiles are billed. The
  # markers must change while the map itself is the same map.
  test "the map gains a pin without being rebuilt" do
    open_trip("map")
    assert_selector ".map-canvas .leaflet-container", wait: 5
    before = pin_count
    # Stamp the live Leaflet element: if the map is torn down and rebuilt, the
    # stamp goes with it.
    page.execute_script("document.querySelector('.map-canvas .leaflet-container').dataset.stamp = 'original'")

    add_activity("Rooftop bar", located: true)

    assert_equal before + 1, pin_count_after(before), "the new pin should arrive on the map"
    assert_equal "original",
      page.evaluate_script("document.querySelector('.map-canvas .leaflet-container').dataset.stamp"),
      "the map was rebuilt — that re-fetches tiles, which cost money"
    # The list beside the map is the same data, and morphs from the server.
    assert_selector ".map-row", text: "Rooftop bar", visible: :all
  end

  # A refresh landing on an open form re-renders it under your hands. It has to
  # wait its turn.
  test "a broadcast does not disturb a form you are filling in" do
    open_trip("events")
    find("a", text: "Add activity", match: :first).click
    assert_selector "dialog[open]"
    fill_in "Name", with: "Half-typed thought"

    add_activity("Rooftop bar")
    sleep 1.5 # long enough for a refresh to have landed if it were going to

    assert_selector "dialog[open]"
    assert_equal "Half-typed thought", find("input[name='event[name]']").value

    # Closing the dialog lets the held refresh through.
    find("dialog[open] [aria-label='Close']", match: :first).click
    assert_text "Rooftop bar", wait: 5
  end

  # A trip left open in a background tab would otherwise re-render on every edit
  # anyone makes, and the reader sees the result of exactly one of them.
  test "a hidden tab waits until someone is looking at it again" do
    open_trip("events")
    hide_page

    add_activity("Rooftop bar")
    sleep 1.5 # long enough for a refresh to have landed if it were going to

    assert_no_text "Rooftop bar"

    show_page
    assert_text "Rooftop bar", wait: 5
  end

  # A busy conversation must not re-render the whole page for everyone on every
  # line: only the counts around the message change, so only those are sent.
  test "a chat message moves the unread badge without re-rendering the page" do
    open_trip("events")
    # Stamp the page: a full refresh morphs the events list, and the stamp on a
    # replaced node would go with it.
    page.execute_script("document.querySelector('#chat-nav-badge').dataset.stamp = 'original'")
    page.execute_script("document.querySelector('[data-tab-name=\"events\"][data-tabs-target=\"panel\"] .app-card').dataset.stamp = 'original'")
    assert_no_selector "#chat-nav-badge .nav-count"

    perform_enqueued_jobs do
      @beach.general_conversation.messages.create!(user: users(:alice), body: "anyone up for dinner?")
    end

    assert_selector "#chat-nav-badge .nav-count", text: "1", wait: 5
    assert_selector "#unread_conversation_#{@beach.general_conversation.id} .nav-count", text: "1", visible: :all
    # The same number is on screen twice — the desktop nav row and the phone's
    # bottom bar — and both have to move.
    assert_selector "#chat-bar-badge .nav-count", text: "1", visible: :all
    # The rest of the page was never touched.
    assert_equal "original",
      page.evaluate_script("document.querySelector('[data-tab-name=\"events\"][data-tabs-target=\"panel\"] .app-card').dataset.stamp"),
      "a message re-rendered the whole page — only the badges should have moved"
  end

  # ---- What an update must not take away from the reader --------------------
  #
  # A morph rewrites the page from a server that knows nothing about what the
  # reader has opened, collapsed or filtered. Each of these was a real regression.

  test "the conversation you are reading stays open" do
    open_trip("chat")
    within("[data-tab-name='chat'][data-tabs-target='panel']") { click_link "General" }
    assert_selector "turbo-frame#chat textarea", wait: 5

    add_activity("Rooftop bar")
    # It lands in the Events panel, which is rendered but hidden while Chat is open.
    assert_selector "[data-tab-name='events'] .app-card", text: "Rooftop bar", visible: :all, wait: 5

    assert_selector "turbo-frame#chat textarea" # the composer: the chat is still open
    assert_text "No messages yet"
  end

  test "a section you collapsed stays collapsed" do
    open_trip("events")
    toggle = first("[data-tab-name='events'] [data-action*='disclosure#toggle']")
    toggle.click
    assert_selector "[data-tab-name='events'] [data-disclosure-target='body'][hidden]", visible: :all

    add_activity("Rooftop bar")
    assert_text "Rooftop bar", wait: 5

    assert_selector "[data-tab-name='events'] [data-disclosure-target='body'][hidden]", visible: :all,
      count: 1
  end

  test "the days you filtered the map to stay filtered" do
    @beach.events.create!(name: "Pinned", kind: :activity, status: :confirmed, created_by: users(:alice),
                          starts_at: Time.zone.parse("2026-08-02 10:00"),
                          latitude: 38.72, longitude: -9.14, location: "Lisbon")
    open_trip("map")
    assert_selector ".map-canvas .leaflet-container", wait: 5
    all(".map-day").first.click # narrow to a single day
    assert_selector ".map-day[aria-pressed='true']", count: 1
    label = find("[data-map-filter-target='rangeLabel']").text

    add_activity("Rooftop bar", located: true)
    assert_selector ".map-row", text: "Rooftop bar", visible: :all, wait: 5

    assert_selector ".map-day[aria-pressed='true']", count: 1, wait: 2
    assert_equal label, find("[data-map-filter-target='rangeLabel']").text
  end

  private

  # Alice, from the other side of the trip. Saving here fires the same
  # after_commit the app fires in production.
  def add_activity(name, located: false)
    coords = located ? { latitude: 38.72, longitude: -9.14, location: "Lisbon" } : {}
    perform_enqueued_jobs do
      @beach.events.create!(name: name, kind: :activity, status: :confirmed,
                            created_by: users(:alice),
                            starts_at: Time.zone.parse("2026-08-03 19:00"), **coords)
    end
  end

  # Chrome only reports a real background tab, which a test cannot arrange — so
  # the page is told it is hidden the way the browser would tell it.
  def hide_page
    page.execute_script(<<~JS)
      Object.defineProperty(document, "visibilityState", { configurable: true, get: () => "hidden" })
      document.dispatchEvent(new Event("visibilitychange"))
    JS
  end

  def show_page
    page.execute_script(<<~JS)
      Object.defineProperty(document, "visibilityState", { configurable: true, get: () => "visible" })
      document.dispatchEvent(new Event("visibilitychange"))
    JS
  end

  def pin_count
    page.evaluate_script("document.querySelectorAll('.map-canvas .leaflet-marker-icon').length")
  end

  # Pins arrive over a websocket, so the count has to be waited for rather than
  # read once.
  def pin_count_after(before)
    20.times do
      count = pin_count
      return count if count != before

      sleep 0.25
    end
    pin_count
  end
end
