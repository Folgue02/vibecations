require "test_helper"

# What Home states in each phase: which cards are there, which are deliberately
# absent, and where each one leads. Rendering is server-side
# (widgets are chosen from the data, not by JS), so this is all assertable
# without a browser.
class TripHomeCardsTest < ActionDispatch::IntegrationTest
  setup do
    @alice = users(:alice)   # author
    @bob = users(:bob)       # guide
    @carol = users(:carol)
    @beach = vacations(:beach) # planning
  end

  # ---- The hero ---------------------------------------------------------

  test "the hero states the pace as a solid chip" do
    @beach.update!(start_date: Date.current + 6, end_date: Date.current + 12)
    sign_in @alice
    get vacation_path(@beach)
    assert_select ".hero-chip.hero-chip-solid", text: "6 days to go"
  end

  test "only someone who may edit the trip is invited to add a cover photo" do
    sign_in @alice
    get vacation_path(@beach)
    assert_select ".hero-chip-dashed", 1

    sign_in @bob # a guide may not edit the trip itself
    get vacation_path(@beach)
    assert_select ".hero-chip-dashed", 0
  end

  # ---- Needs attention --------------------------------------------------

  test "the warnings card is absent when there is nothing wrong" do
    cover_everything!
    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card='attention']", 0
  end

  test "the warnings card carries the count and links each row to the tab that fixes it" do
    @beach.update!(budget: 1) # cheap over-budget warning
    @beach.cost_lines.create!(amount: 100, category: :misc)
    sign_in @alice
    get vacation_path(@beach)

    assert_select "[data-home-card='attention'] .caps-label", /Needs attention · \d/
    assert_select "[data-home-card='attention'] a[href=?]", vacation_path(@beach, tab: "finances")
    assert_select "[data-home-card='attention'] a[href=?]", vacation_path(@beach, tab: "stays")
  end

  # ---- Money ------------------------------------------------------------

  test "no target means no axis, and only a manager is told to set one" do
    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card='money'] .axis", 0
    assert_select "[data-home-card='money']", text: /Set a target/

    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    sign_in @carol
    get vacation_path(@beach)
    assert_select "[data-home-card='money']", text: /No budget target yet/
    assert_select "[data-home-card='money']", { text: /Set a target/, count: 0 }
  end

  test "a target with no pledges draws one fill and one mark" do
    @beach.update!(budget: 500)
    @beach.cost_lines.create!(amount: 250, category: :misc)
    sign_in @alice
    get vacation_path(@beach)

    assert_select "[data-home-card='money'] .axis-mark", 1
    assert_select "[data-home-card='money'] .meter-fill.meter-warning", 0
    assert_select "[data-home-card='money']", text: /left/
  end

  test "pledges add a second mark" do
    @beach.update!(budget: 500)
    @beach.pledges.create!(user: @alice, amount: 200)
    sign_in @alice
    get vacation_path(@beach)

    assert_select "[data-home-card='money'] .axis-mark", 2
    assert_select "[data-home-card='money'] .axis-mark.axis-mark-funds", 1
  end

  test "over target takes the warning tone, and the target mark moves inward" do
    @beach.update!(budget: 100)
    @beach.cost_lines.create!(amount: 400, category: :misc)
    sign_in @alice
    get vacation_path(@beach)

    assert_select "[data-home-card='money'] .meter-fill.meter-warning"
    assert_select "[data-home-card='money'] .text-app-warning"
    assert_select "[data-home-card='money']", text: /over/
    # The axis runs to the cost, so the fill fills it and the target sits at 25%.
    assert_select "[data-home-card='money'] .meter-fill[style*='width: 100.0%']"
    assert_select "[data-home-card='money'] .axis-mark[style*='--at: 25.0%']"
  end

  test "pledges over the target push the target mark inward too" do
    @beach.update!(budget: 200)
    @beach.pledges.create!(user: @alice, amount: 400)
    sign_in @alice
    get vacation_path(@beach)

    assert_select "[data-home-card='money'] .axis-mark.axis-mark-funds[style*='--at: 100.0%']"
    assert_select "[data-home-card='money'] .axis-mark[style*='--at: 50.0%']"
  end

  # ---- Plan coverage ----------------------------------------------------

  test "coverage says what is missing, and links to Stays" do
    sign_in @alice
    get vacation_path(@beach)
    # The card itself is deliberately not a link — it holds a strip of
    # selectable days, and buttons can't live inside an anchor. The door into
    # Stays is the header chip.
    assert_select "[data-home-card='coverage'] a[href=?]", vacation_path(@beach, tab: "stays")
    assert_select "[data-home-card='coverage']", text: /nights uncovered/
    assert_select "[data-home-card='coverage']", text: /with nothing on them/
    assert_select "[data-home-card='coverage'] [data-coverage-strip-slot]" # stage 3 goes here
  end

  test "a fully covered plan says so instead" do
    cover_everything!
    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card='coverage']", text: /Every night has a place to stay/
  end

  test "an open-ended trip says its coverage can't be counted" do
    @beach.update!(end_date: nil)
    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card='coverage']", text: /no end date yet/
  end

  # ---- Suggestions ------------------------------------------------------

  test "the suggestions card differs by role and is absent with nothing pending" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    @beach.events.create!(name: "Museum trip", kind: :activity, suggested_by: @carol, status: :suggested)

    sign_in @alice # may approve
    get vacation_path(@beach)
    assert_select "[data-home-card='suggestions']", text: /waiting on you/
    assert_select "[data-home-card='suggestions']", text: /Museum trip/
    assert_select "[data-home-card='suggestions'] a[href=?]", vacation_path(@beach, tab: "events")

    sign_in @carol # the proposer
    get vacation_path(@beach)
    assert_select "[data-home-card='suggestions']", text: /waiting on the guides/

    sign_in @bob # a guide approves too, so they see the queue rather than their own
    get vacation_path(@beach)
    assert_select "[data-home-card='suggestions']", text: /waiting on you/
  end

  test "a tourist with nothing pending gets no suggestions card" do
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    @beach.events.create!(name: "Museum", kind: :activity, suggested_by: @bob, status: :suggested)
    sign_in @carol
    get vacation_path(@beach)
    assert_select "[data-home-card='suggestions']", 0
  end

  # ---- Chat -------------------------------------------------------------

  test "the chat card previews the last messages and badges the unread count" do
    channel = @beach.general_conversation
    channel.messages.create!(user: @bob, body: "Booked the flights")
    channel.messages.create!(user: @bob, body: "Bob added the stay Villa", system: true)

    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card='chat'] a[href=?]", vacation_path(@beach, tab: "chat")
    assert_select "[data-home-card='chat']", text: /Booked the flights/
    assert_select "[data-home-card='chat']", { text: /added the stay/, count: 0 } # system lines stay out
    assert_select "[data-home-card='chat'] .nav-count", text: /1 unread/
  end

  test "a trip with nothing said yet has no chat card at all" do
    # A card whose only content is "there is no content" is the thing Home must
    # never do — the guidance block (stage 4) is what fills that space, with
    # something the reader can act on.
    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card='chat']", 0
  end

  # ---- Preplan ----------------------------------------------------------

  test "a trip in its first hour invites rather than looking broken" do
    idea = idea_trip!
    sign_in @alice
    get vacation_path(idea)

    assert_select "[data-home-card='first-hour']", text: /Nothing proposed yet/
    assert_select "[data-home-card='first-hour'][href=?]", vacation_path(idea, tab: "dates")
    assert_select "[data-home-card='waiting']", 0  # no question has been asked yet
    assert_select "[data-home-card='standing']", 0
    assert_select "[data-home-card='members']"     # who's in is always worth stating
  end

  test "waiting on names who hasn't voted, per question, and goes when everyone has" do
    idea = idea_trip!
    proposal = idea.date_proposals.create!(proposed_by: @bob, start_date: Date.current + 10,
                                           end_date: Date.current + 14)
    sign_in @alice
    get vacation_path(idea)
    assert_select "[data-home-card='waiting'] .caps-label", /Waiting on · 2/
    assert_select "[data-home-card='waiting']", text: /voted on the dates/
    assert_select "[data-home-card='waiting'] a[href=?]", vacation_path(idea, tab: "dates")
    assert_select "[data-home-card='waiting']", { text: /voted on a vision/, count: 0 }

    proposal.toggle_vote(@alice)
    proposal.toggle_vote(@bob)
    get vacation_path(idea)
    assert_select "[data-home-card='waiting']", 0
  end

  test "where it stands names the front-runner and its margin" do
    idea = idea_trip!
    leader = idea.date_proposals.create!(proposed_by: @alice, start_date: Date.current + 10,
                                         end_date: Date.current + 14)
    idea.date_proposals.create!(proposed_by: @bob, start_date: Date.current + 30,
                                end_date: Date.current + 34)
    leader.toggle_vote(@alice)
    leader.toggle_vote(@bob)
    vision = idea.visions.create!(proposed_by: @bob, body: "Slow, food-focused, no rushing")
    vision.toggle_vote(@alice)

    sign_in @alice
    get vacation_path(idea)
    assert_select "[data-home-card='standing']", text: /ahead by 2/
    assert_select "[data-home-card='standing']", text: /Slow, food-focused/
    assert_select "[data-home-card='standing']", text: /1 vote · the only proposal/
    assert_select "[data-home-card='standing'] a[href=?]", vacation_path(idea, tab: "vision")
    assert_select "[data-home-card='first-hour']", 0
  end

  test "the members card counts the roster and notes invitations only to an inviter" do
    idea = idea_trip!
    idea.memberships.create!(user: @carol, role: :tourist, status: :pending)

    sign_in @alice
    get vacation_path(idea)
    assert_select "[data-home-card='members']", text: /2 people/
    assert_select "[data-home-card='members']", text: /1 invitation still pending/

    sign_in @bob # a guide on an author-only-invites trip
    idea.update!(invite_policy: :author_only)
    get vacation_path(idea)
    assert_select "[data-home-card='members']", { text: /still pending/, count: 0 }
  end

  # ---- On course --------------------------------------------------------

  test "today lists today's activities, and right now names the one underway" do
    # Anchored to midday, not to "now": seeding an event at `1.hour.ago` puts it
    # on *yesterday* when the suite runs just after midnight, and Today then
    # correctly drops it once it has also ended — a real rule failing a test that
    # assumed relative times stay inside the current day.
    travel_to Time.zone.now.midday do
      run_today_and_right_now_assertions
    end
  end

  def run_today_and_right_now_assertions
    on_course!
    swim = @beach.events.create!(name: "Sunset swim", kind: :activity,
                                 starts_at: 1.hour.ago, ends_at: 2.hours.from_now)
    @beach.update!(status: :on_course)

    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card='right-now']", text: /Sunset swim/
    assert_select "[data-home-card='right-now'][href=?]", vacation_path(@beach, tab: "events")
    assert_select "[data-home-card='today']", text: /Sunset swim/

    swim.update!(starts_at: 3.hours.ago, ends_at: 2.hours.ago)
    get vacation_path(@beach)
    assert_select "[data-home-card='right-now']", 0 # nothing is underway; Today leads
    assert_select "[data-home-card='today']", text: /Sunset swim/
  end

  test "a free day says so rather than vanishing" do
    on_course!
    @beach.update!(status: :on_course)
    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card='today']", text: /a free day/
  end

  test "no stay for tonight takes the warning tone; a booked one names its address" do
    on_course!
    @beach.update!(status: :on_course)
    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card='tonight'] .text-app-warning"
    assert_select "[data-home-card='tonight']", text: /No stay covers tonight/

    @beach.update!(status: :planning)
    @beach.stays.create!(name: "Seaside villa", address: "12 Harbour Road",
                         start_date: Date.current - 1, end_date: Date.current + 2)
    @beach.update!(status: :on_course)
    get vacation_path(@beach)
    assert_select "[data-home-card='tonight']", text: /Seaside villa/
    assert_select "[data-home-card='tonight']", text: /12 Harbour Road/
    assert_select "[data-home-card='tonight'] .text-app-warning", 0
  end

  test "a tourist who may not add a stay is told the fact, not what to do" do
    on_course!
    @beach.memberships.create!(user: @carol, role: :tourist, status: :accepted)
    @beach.update!(status: :on_course, allow_suggestions: false)

    sign_in @carol
    get vacation_path(@beach)
    assert_select "[data-home-card='tonight']", text: /No stay covers tonight/
    assert_select "[data-home-card='tonight']", { text: /Open Stays to add/, count: 0 }

    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card='tonight']", text: /Open Stays to add/
  end

  test "arrivals and departures name who is moving, and are absent when nobody is" do
    on_course!
    @beach.update!(status: :on_course)
    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card='travel']", 0

    @beach.travel_plans.create!(user: @bob, arrival_on: Date.current, arrival_time: "14:30")
    get vacation_path(@beach)
    assert_select "[data-home-card='travel']", text: /Arrives today/
    assert_select "[data-home-card='travel']", text: /14:30/
    assert_select "[data-home-card='travel'] a[href=?]", vacation_path(@beach, tab: "travel")
  end

  test "every Home card that names people reaches their profile" do
    @beach.general_conversation.messages.create!(user: @bob, body: "Booked the flights")
    @beach.events.create!(name: "Museum trip", kind: :activity, suggested_by: @bob, status: :suggested)
    sign_in @alice

    # Planning: the suggestions queue and the chat teaser both name someone.
    get vacation_path(@beach)
    assert_select "[data-home-card='suggestions'] a[href=?]", user_path(@bob)
    assert_select "[data-home-card='chat'] a[href=?]", user_path(@bob)
    assert_no_person_card_is_a_link

    # On course: arrivals & departures.
    on_course!
    @beach.update!(status: :on_course)
    @beach.travel_plans.create!(user: @bob, arrival_on: Date.current, arrival_time: "14:30")
    get vacation_path(@beach)
    assert_select "[data-home-card='travel'] a[href=?]", user_path(@bob)
    assert_no_person_card_is_a_link

    # Finished: who came.
    @beach.update!(status: :finished)
    get vacation_path(@beach)
    assert_select "[data-home-card='who-came'] a[href=?]", user_path(@bob)
    assert_no_person_card_is_a_link
  end

  test "preplan's members card reaches profiles and keeps its door into the roster" do
    idea = idea_trip!
    sign_in @alice
    get vacation_path(idea)

    assert_select "a[data-home-card='members']", 0
    assert_select "[data-home-card='members'] a[href=?]", vacation_path(idea, tab: "members")
    idea.participants.first(TripHome::NAME_PREVIEW).each do |person|
      assert_select "[data-home-card='members'] a[href=?]", user_path(person)
    end
  end

  # ---- Finished ---------------------------------------------------------

  test "the finished money card states the planned total and says so" do
    @beach.update!(budget: 1000)
    @beach.cost_lines.create!(amount: 400, category: :misc)
    @beach.update!(status: :finished)

    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card='final-money'] .caps-label", text: "Planned total"
    assert_select "[data-home-card='final-money']", text: /Money shown is planned, not logged spending/
    assert_select "[data-home-card='final-money']", text: /per person, planned/
    # The app has no idea what anyone actually spent, and never claims to.
    assert_select "[data-home-card='final-money']", { text: /Spent|spent(?! spending)/, count: 0 }
    assert_select "[data-home-card='final-money'] .axis-mark", 1
  end

  test "best loved names the best balance, and is absent when reactions are off" do
    loved = @beach.events.create!(name: "Sunset swim", kind: :activity)
    loved.reactions.create!(user: @alice, reaction: "beautiful")
    @beach.update!(status: :finished)

    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card='best-loved']", text: /Sunset swim/
    assert_select "[data-home-card='best-loved']", text: /1 reaction/

    @beach.update!(reactions_enabled: false)
    get vacation_path(@beach)
    assert_select "[data-home-card='best-loved']", 0
    assert_select "[data-home-card='totals']", { text: /Reactions/, count: 0 }
  end

  test "the mosaic is absent when nobody uploaded a photo" do
    @beach.update!(status: :finished)
    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card='photos']", 0
  end

  test "the totals count the trip up, and who came reads from shared travel" do
    @beach.stays.create!(name: "Villa", start_date: @beach.start_date,
                         end_date: @beach.start_date + 3, price: 400)
    @beach.travel_plans.create!(user: @bob, arrival_on: @beach.start_date,
                                departure_on: @beach.start_date + 3)
    @beach.update!(status: :finished)

    sign_in @alice
    get vacation_path(@beach)
    assert_select "[data-home-card='totals']", text: /Stays/
    assert_select "[data-home-card='totals']", text: /3 nights/
    assert_select "[data-home-card='who-came'] a[href=?]", vacation_path(@beach, tab: "travel")
    assert_select "[data-home-card='who-came']", text: /4 days/       # bob shared a plan
    assert_select "[data-home-card='who-came']", text: /2 people/
  end

  test "the chat teaser closes every phase but finished" do
    @beach.general_conversation.messages.create!(user: @bob, body: "Booked the flights")
    sign_in @alice

    @beach.update!(status: :on_course)
    get vacation_path(@beach)
    assert_select "[data-home-card='chat']"

    @beach.update!(status: :finished)
    get vacation_path(@beach)
    assert_select "[data-home-card='chat']", 0
  end

  # ---- The retired panels -----------------------------------------------

  test "the Now and Summary panels are gone from every phase" do
    sign_in @alice
    %i[planning on_course finished].each do |phase|
      @beach.update!(status: phase)
      get vacation_path(@beach)
      assert_select "[data-tab-name='now']", 0, "a Now control survived in #{phase}"
      assert_select "[data-tab-name='summary']", 0, "a Summary control survived in #{phase}"
    end
  end

  private

  # No card that names people may itself be a link — a profile link cannot nest
  # inside an anchor, which is exactly what made those people unreachable.
  def assert_no_person_card_is_a_link
    %w[travel chat suggestions who-came members].each do |card|
      assert_select "a[data-home-card='#{card}']", 0, "#{card} must not be a link wrapping its people"
    end
  end

  # A dateless idea trip with alice (author) and bob (accepted).
  def idea_trip!
    idea = Vacation.create!(name: "Someday somewhere", author: @alice, status: :preplan)
    idea.memberships.create!(user: @bob, role: :guide, status: :accepted)
    idea
  end

  # Move the beach trip's dates around today while it's still planning, so
  # content can be created against them.
  def on_course!
    @beach.update!(start_date: Date.current - 2, end_date: Date.current + 3)
  end

  # A stay over every night and an activity on every day, so nothing is
  # uncovered and no warning fires.
  def cover_everything!
    @beach.stays.create!(name: "Villa", start_date: @beach.start_date, end_date: @beach.end_date)
    (@beach.start_date..@beach.end_date).each_with_index do |day, i|
      @beach.events.create!(name: "Day #{i}", kind: :activity, starts_at: day, all_day: true)
    end
  end
end
