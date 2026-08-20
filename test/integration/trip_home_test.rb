require "test_helper"

# What Home states during the planning phase: which cards are there, which are
# deliberately absent, and where each one leads. Rendering is server-side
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
    assert_select "[data-home-card='coverage'][href=?]", vacation_path(@beach, tab: "stays")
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
    assert_select "[data-home-card='suggestions'][href=?]", vacation_path(@beach, tab: "events")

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
    assert_select "[data-home-card='chat'][href=?]", vacation_path(@beach, tab: "chat")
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

  # ---- Phases -----------------------------------------------------------

  test "the planning grid is planning's alone until stage 2b" do
    sign_in @alice
    %i[preplan on_course finished].each do |phase|
      @beach.update!(status: phase, start_date: @beach.start_date)
      get vacation_path(@beach)
      assert_select ".home-grid", 0, "the planning grid rendered in #{phase}"
    end
  end

  private

  # A stay over every night and an activity on every day, so nothing is
  # uncovered and no warning fires.
  def cover_everything!
    @beach.stays.create!(name: "Villa", start_date: @beach.start_date, end_date: @beach.end_date)
    (@beach.start_date..@beach.end_date).each_with_index do |day, i|
      @beach.events.create!(name: "Day #{i}", kind: :activity, starts_at: day, all_day: true)
    end
  end
end
