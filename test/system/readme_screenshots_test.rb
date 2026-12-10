require "application_system_test_case"

# Regenerates the screenshots in docs/screenshots/ that the README shows.
# Skipped in the normal suite; run it on purpose:
#
#   SCREENSHOTS=1 bin/rails test test/system/readme_screenshots_test.rb
#
# It builds a richer demo trip than the fixtures (in the test transaction, so
# nothing persists), then captures desktop and phone views in a few themes.
class ReadmeScreenshotsTest < ApplicationSystemTestCase
  OUT = Rails.root.join("docs/screenshots")

  setup do
    skip "set SCREENSHOTS=1 to regenerate the README screenshots" unless ENV["SCREENSHOTS"]
    FileUtils.mkdir_p(OUT)
    build_demo_trip
    sign_in_as @alice
  end

  test "capture README screenshots" do
    desktop
    shoot "trip-home", vacation_path(@trip)
    shoot "itinerary", vacation_path(@trip, tab: "events")
    shoot "finances", vacation_path(@trip, tab: "finances")
    shoot "travel", vacation_path(@trip, tab: "travel")
    shoot("chat", vacation_path(@trip, tab: "chat")) { open_general_chat }
    shoot "map", vacation_path(@trip, tab: "map"), wait: 3
    shoot "trips", vacations_path

    @alice.update!(theme: "dark")
    shoot "trip-home-dark", vacation_path(@trip)
    shoot "itinerary-dark", vacation_path(@trip, tab: "events")

    phone
    @alice.update!(theme: "sakura")
    shoot "mobile-home", vacation_path(@trip)
    @alice.update!(theme: "deep_sea")
    shoot "mobile-itinerary", vacation_path(@trip, tab: "events")
    @alice.update!(theme: "sunset")
    shoot("mobile-chat", vacation_path(@trip, tab: "chat")) { open_general_chat }
  end

  private

  def desktop
    page.driver.browser.execute_cdp("Emulation.clearDeviceMetricsOverride")
    page.driver.browser.manage.window.resize_to(1440, 1000)
  end

  def phone
    page.driver.browser.execute_cdp("Emulation.setDeviceMetricsOverride",
      width: 390, height: 844, deviceScaleFactor: 2, mobile: true)
  end

  def shoot(name, path, wait: 0.8)
    visit path
    yield if block_given?
    sleep wait
    page.save_screenshot(OUT.join("#{name}.png").to_s)
  end

  def open_general_chat
    find("[data-tab-name='chat'][data-tabs-target='panel']", visible: true)
      .find("span", text: "General", match: :first).click
    assert_text "On it, I'll reserve for 5"
  end

  def build_demo_trip
    @alice = users(:alice)
    @alice.update!(nickname: "Alice", bio: "Always the one with the spreadsheet.")
    bob   = users(:bob).tap   { |u| u.update!(nickname: "Bob") }
    carol = users(:carol).tap { |u| u.update!(nickname: "Carol") }
    dan   = User.create!(email: "dan@example.com", password: "password123", nickname: "Dan")
    eve   = User.create!(email: "eve@example.com", password: "password123", nickname: "Eve")
    crew  = [ bob, carol, dan, eve ]
    crew.each do |u|
      Friendship.find_or_create_by!(user: @alice, friend: u) { |f| f.status = :accepted }
    end

    start = Date.current + 40
    @trip = Vacation.create!(
      name: "Lisbon & the coast", author: @alice, currency: "EUR", budget: 4200,
      description: "A week of pastéis, viewpoints and beach days — with a day trip to Sintra.",
      start_date: start, end_date: start + 6
    )
    @trip.memberships.create!(user: bob, role: :guide, status: :accepted, invited_by: @alice)
    [ carol, dan, eve ].each do |u|
      @trip.memberships.create!(user: u, role: :tourist, status: :accepted, invited_by: @alice)
    end

    # A second, earlier-stage trip so the trips list isn't a single card.
    Vacation.create!(name: "Ski week in the Alps", author: bob, status: :preplan,
                     description: "Somewhere snowy in February.")
      .memberships.create!(user: @alice, status: :accepted)
    Vacation.create!(name: "Porto weekend", author: @alice,
                     start_date: Date.current - 120, end_date: Date.current - 117, status: :finished)

    at = ->(day, h, m = 0) { (start + day).in_time_zone.change(hour: h, min: m) }

    alfama = event("Alfama", :place, "🏘️", "Alfama, Lisbon", 38.7118, -9.1300, at[0, 0], all_day: true, ends_at: at[1, 0])
    event("Miradouro de Santa Luzia", :activity, "🌅", "Largo Santa Luzia", 38.7116, -9.1302, at[0, 18, 30], ends_at: at[0, 20], parent: alfama)
    event("Fado dinner", :activity, "🎶", "Rua de São Miguel", 38.7112, -9.1290, at[0, 21], ends_at: at[0, 23], price: 45, parent: alfama)
    tram = event("Tram 28 ride", :activity, "🚋", "Martim Moniz", 38.7166, -9.1361, at[1, 10], ends_at: at[1, 11, 30], price: 3)
    belem = event("Belém", :place, "🏛️", "Belém, Lisbon", 38.6916, -9.2160, at[2, 0], all_day: true)
    event("Jerónimos Monastery", :activity, "⛪", "Praça do Império", 38.6979, -9.2068, at[2, 10], ends_at: at[2, 12], price: 12, parent: belem)
    pasteis = event("Pastéis de Belém", :activity, "🥧", "Rua de Belém 84", 38.6975, -9.2032, at[2, 12, 30], ends_at: at[2, 13, 15], price: 6, parent: belem)
    sintra = event("Day trip to Sintra", :activity, "🏰", "Sintra", 38.7876, -9.3904, at[3, 8, 30], ends_at: at[3, 19], price: 40)
    event("Beach day in Cascais", :activity, "🏖️", "Praia da Rainha, Cascais", 38.6970, -9.4200, at[4, 0], all_day: true)
    event("LX Factory market", :activity, "🛍️", "LX Factory", 38.7036, -9.1786, at[5, 11], ends_at: at[5, 14])
    event("Surf lesson in Ericeira", :activity, "🏄", "Ericeira", 38.9631, -9.4153, nil, suggested_by: dan)

    { tram => [ [ bob, "fun" ], [ carol, "worth_it" ] ],
      pasteis => [ [ bob, "worth_it" ], [ carol, "beautiful" ], [ dan, "fun" ], [ eve, "worth_it" ] ],
      sintra => [ [ eve, "beautiful" ], [ dan, "tiring" ] ] }.each do |ev, list|
      list.each { |u, r| ev.reactions.create!(user: u, reaction: r) }
    end

    stay = @trip.stays.create!(name: "Alfama Guesthouse", address: "Rua dos Remédios 45, Lisbon",
      latitude: 38.7125, longitude: -9.1265, start_date: start, end_date: start + 4,
      price: 140, per_day: true, created_by: @alice,
      description: "Tiled courtyard, rooftop terrace, five minutes from the viewpoints.")
    [ [ bob, "cozy" ], [ carol, "central" ], [ eve, "pretty" ] ].each { |u, r| stay.reactions.create!(user: u, reaction: r) }
    @trip.stays.create!(name: "Cascais Surf House", address: "Av. Marginal, Cascais",
      latitude: 38.6979, longitude: -9.4215, start_date: start + 4, end_date: start + 6,
      price: 260, per_day: true, created_by: bob)
    @trip.stays.create!(name: "Sintra Garden Villa", address: "Sintra", latitude: 38.7980, longitude: -9.3880,
      start_date: start + 4, end_date: start + 6, price: 310, per_day: true,
      status: :suggested, suggested_by: carol)

    { "Airport transfers" => [ :transport, 90 ], "Groceries" => [ :food, 180 ], "Museum passes" => [ :tickets, 75 ] }
      .each { |label, (cat, amt)| @trip.cost_lines.create!(label: label, category: cat, amount: amt, created_by: @alice) } if @trip.respond_to?(:cost_lines)

    { @alice => 900, bob => 800, carol => 650, dan => 500 }.each { |u, amt| @trip.pledges.create!(user: u, amount: amt) }

    [ [ @alice, "plane", "TP1351", 0, "11:40", 6, "18:05", "London" ],
      [ bob, "plane", "FR8341", 0, "09:15", 6, "20:30", "Madrid" ],
      [ carol, "train", "IC 521", 0, "14:20", 5, "16:00", "Porto" ],
      [ dan, "car", nil, 1, "10:00", 6, "12:00", "Seville" ] ].each do |u, mode, ref, ad, at_t, dd, dt, from|
      @trip.travel_plans.create!(user: u,
        arrival_state: "scheduled", arrival_mode: mode, arrival_reference: ref, arrival_on: start + ad,
        arrival_time: at_t, arrival_place: "Lisbon", departure_state: "scheduled", departure_mode: mode,
        departure_reference: ref, departure_on: start + dd, departure_time: dt, departure_place: from)
    end

    chat = @trip.general_conversation
    [ [ bob, "Booked my flight! Landing 9:15 on day one ✈️" ],
      [ carol, "Train from Porto for me, I'll be there by lunch" ],
      [ dan, "Could we squeeze in a surf lesson? Added it as a suggestion 🏄" ],
      [ @alice, "Love it. The Cascais days are free so that could work" ],
      [ eve, "Whoever books the fado dinner — I'm in, no seafood please 🙏" ],
      [ bob, "On it, I'll reserve for 5 at 21:00" ] ].each_with_index do |(u, body), i|
      chat.messages.create!(user: u, body: body, created_at: (60 - i * 7).minutes.ago)
    end
  end

  def event(name, kind, emoji, location, lat, lng, starts_at, all_day: false, ends_at: nil, price: nil,
            parent: nil, suggested_by: nil)
    ev = @trip.events.create!(name: name, kind: kind, emoji: emoji, location: location,
      latitude: lat, longitude: lng, starts_at: starts_at, ends_at: ends_at, all_day: all_day,
      parent: parent, created_by: @alice, suggested_by: suggested_by,
      status: suggested_by ? :suggested : :confirmed)
    ev.cost_lines.create!(amount: price, category: :tickets, label: "Per person") if price && ev.respond_to?(:cost_lines)
    ev
  end
end
