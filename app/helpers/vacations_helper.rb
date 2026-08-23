module VacationsHelper
  # Label + accent colour for each lifecycle state.
  VACATION_STATUS_META = {
    "preplan" => {
      label: "Idea", color: "#f59e0b",
      blurb: "No dates yet. Invite people and, in the group chat, propose and vote on candidate dates and a shared vision. The author locks in the winners to begin planning."
    },
    "planning" => {
      label: "Planning", color: "#6366f1",
      blurb: "The dates are set. Build the itinerary together — places, activities and stays — and the budget. Anyone can suggest; guides approve."
    },
    "on_course" => {
      label: "On course", color: "#10b981",
      blurb: "The trip is underway. Home shows what's on today, who arrives and where you sleep tonight, and you react to what's still ahead. New events must be scheduled in the future."
    },
    "finished" => {
      label: "Finished", color: "#64748b",
      blurb: "The trip is over. Everything becomes read-only and Home sums it up — the totals, the photos and who came. The author can reopen it to make further changes."
    }
  }.freeze

  # Lifecycle phases in chronological order (preplan is opt-in at creation).
  PHASE_ORDER = %w[preplan planning on_course finished].freeze

  # The theme token each phase's dot takes in the compact trip controls (the
  # mobile trip bar and the sidebar trip block). A token, not a hex, so the dot
  # reads right in all seven themes — VACATION_STATUS_META's `color` is the
  # older theme-neutral hex used by the badge and the hero chip.
  VACATION_PHASE_TOKEN = {
    "preplan" => "--warning", "planning" => "--accent",
    "on_course" => "--success", "finished" => "--muted"
  }.freeze

  # ---- Trip page tabs ---------------------------------------------------
  # The open panel is decided server-side (TripPage#trip_tab_param reads ?tab=),
  # so a redirect after a write lands on the tab that owns the action and the
  # page never flashes the wrong panel. The tabs controller only takes over for
  # switching and for a `#name` deep link.

  def trip_active_tab
    @active_tab.presence || "home"
  end

  # Panel names as people read them (nav rows, Home's "Open Stays" lines).
  TRIP_TAB_LABELS = {
    "home" => "Home", "events" => "Events", "stays" => "Stays", "travel" => "Travel",
    "finances" => "Finances", "chat" => "Chat", "dates" => "Dates", "vision" => "Vision",
    "members" => "Members", "map" => "Map"
  }.freeze

  # A panel's heading may be longer than its nav row: the sidebar and the mobile
  # bottom bar are narrow (five slots at 390px), so "Travel" navigates while
  # "Arrivals & Departures" titles the page it opens.
  TRIP_PANEL_TITLES = { "travel" => "Arrivals & Departures" }.freeze

  # One line under a panel's heading saying what the section is for. Written for
  # someone who has just arrived and is deciding whether this is the tab they
  # want — what lives here, not how to use it.
  TRIP_PANEL_BLURBS = {
    "events" => "The itinerary: the places you'll go and what you'll do there, day by day.",
    "stays" => "Where the group sleeps each night, and which nights still have nowhere booked.",
    "travel" => "How everyone gets there and back, so you know who to expect and when.",
    "finances" => "What the plan costs, what the group has pledged, and where the money goes.",
    "chat" => "The group's conversation, plus a log of what everyone has changed.",
    "dates" => "Propose the dates that work for you and vote — the winning range becomes the trip's.",
    "vision" => "Agree what kind of trip this is before anyone starts planning it.",
    "members" => "Who's coming, what they can do, and when they arrive."
  }.freeze

  def trip_tab_label(name)
    TRIP_TAB_LABELS.fetch(name.to_s, name.to_s.humanize)
  end

  def trip_panel_title(name)
    TRIP_PANEL_TITLES.fetch(name.to_s) { trip_tab_label(name) }
  end

  # A link that opens another panel of the trip page. The href is the real ?tab=
  # URL the server reads — so it survives a new tab, a copied link and a reader
  # with no JS — while a plain click is taken by tabs#select and switches panel
  # without a round trip. Home's cards are all built from this.
  def trip_tab_link_to(vacation, tab, html_options = {}, &block)
    data = (html_options[:data] || {}).merge(tab_name: tab, action: "tabs#select")
    link_to vacation_path(vacation, tab: tab), **html_options.merge(data: data), &block
  end

  # The heading every section panel opens with, plus one line saying what the
  # section is for. Home is deliberately without one — its hero already names the
  # page. The title falls back to the nav's own label, so unless a tab needs a
  # longer form the two can't drift.
  def trip_panel_heading(tab)
    blurb = TRIP_PANEL_BLURBS[tab.to_s]

    tag.div class: "space-y-1" do
      concat tag.h2(trip_panel_title(tab), class: "font-display text-xl font-bold")
      concat tag.p(blurb, class: "text-sm text-app-muted max-w-prose") if blurb
    end
  end

  # The door into a tab, as a chip in a Home card's header. A card that names
  # people can't itself be a link — a profile link cannot nest inside an anchor
  # — so this chip carries the navigation the whole surface used to. Plan
  # coverage set the precedent; every card that lists people now follows it.
  def home_card_tab_chip(vacation, tab)
    trip_tab_link_to vacation, tab, class: "text-xs text-app-muted shrink-0 inline-flex items-center gap-1" do
      safe_join([ "Open #{trip_tab_label(tab)} ", icon(:chevron, classes: "h-3.5 w-3.5") ])
    end
  end

  # The hero's countdown pill — solid, so it's the loudest chip in the row. A
  # countdown while planning, "Day 3 of 8" while the trip runs. Nothing to say
  # (preplan has no dates, a finished trip has nowhere left to go) renders
  # nothing rather than an empty chip.
  def trip_pace_chip(home)
    label = home&.pace_label
    return if label.blank?

    content_tag :span, label, class: "hero-chip hero-chip-solid"
  end

  # ---- Home cards -------------------------------------------------------

  # A few names, then a count: "Alice, Bob and 2 more". Naming everyone would
  # turn a five-person trip's card into a paragraph.
  def home_name_list(people, limit: TripHome::NAME_PREVIEW)
    names = people.first(limit).map(&:display_name)
    rest = people.size - names.size
    names << "#{rest} more" if rest.positive?
    names.to_sentence
  end

  # How a preplan field stands, in words. Four cases, and the tie matters: a
  # crown shared two ways is not a front-runner, and saying "1 vote · ahead by 0"
  # would claim it is. `standing` is a TripHome::Standing.
  def home_vote_line(standing)
    return "#{pluralize(standing.total, "proposal")}, no votes yet" if standing.leader.nil?
    return "Tied at #{pluralize(standing.votes, "vote")} with #{pluralize(standing.tied_with, "other")}" if standing.tied_with.positive?
    return "#{pluralize(standing.votes, "vote")} · the only proposal" if standing.total == 1

    "#{pluralize(standing.votes, "vote")} · ahead by #{standing.margin}"
  end

  # A coverage column's accessible name. The two tracks are meaningless to a
  # screen reader, so the whole day has to be sayable: which day it is, whether
  # the night is covered, and how much is on it. `day` is a
  # TripHome::CoverageDay.
  def coverage_day_summary(day)
    night = case day.night
    when :covered then "stay: #{day.stay.name}"
    when :uncovered then "no stay booked for this night"
    else "last day, no night needed"
    end
    planned = day.items.any? ? pluralize(day.items.size, "item") + " planned" : "nothing planned"

    "Day #{day.number}, #{day.date.strftime("%A %-d %B")}. #{night.upcase_first}. #{planned.upcase_first}."
  end

  # `hidden` for every panel but the open one. Returns a safe string so it can
  # be interpolated straight into the tag.
  def trip_panel_hidden(name)
    raw("hidden") unless trip_active_tab == name
  end

  # Appended to a tab control's class list; the controller toggles the same
  # class on click.
  def trip_tab_active_class(name)
    " tab-active" if trip_active_tab == name
  end

  # Phase dot + label line shared by the trip bar and the sidebar trip block.
  def vacation_phase_line(vacation)
    meta = VACATION_STATUS_META.fetch(vacation.status)
    token = VACATION_PHASE_TOKEN.fetch(vacation.status)
    content_tag :span, class: "trip-id-phase" do
      safe_join([
        content_tag(:span, "", class: "trip-id-dot", style: "background-color: var(#{token})"),
        meta[:label]
      ])
    end
  end

  # Two mini month calendars (start month + end month, de-duped) with the range
  # highlighted — the visual for a date proposal.
  def date_range_calendars(from, to)
    months = [ from.beginning_of_month ]
    months << to.beginning_of_month unless to.beginning_of_month == from.beginning_of_month
    safe_join(months.map { |m| month_calendar(m, from, to) })
  end

  def month_calendar(month, from, to)
    cells = (month.beginning_of_month.beginning_of_week(:sunday)..month.end_of_month.end_of_week(:sunday)).to_a
    content_tag :div, class: "text-[11px] w-44" do
      head = content_tag(:div, month.strftime("%B %Y"), class: "font-semibold text-center mb-1")
      dow = content_tag(:div, class: "grid grid-cols-7 text-app-muted mb-0.5") do
        safe_join(%w[S M T W T F S].map { |d| content_tag(:div, d, class: "text-center") })
      end
      grid = content_tag(:div, class: "grid grid-cols-7 gap-0.5") do
        safe_join(cells.map { |day| calendar_cell(day, month, from, to) })
      end
      safe_join([ head, dow, grid ])
    end
  end

  def calendar_cell(day, month, from, to)
    in_month = day.month == month.month
    highlighted = in_month && day.between?(from, to)
    classes = [ "text-center rounded py-0.5" ]
    classes << "opacity-30" unless in_month
    style = highlighted ? "background-color: var(--accent); color: #fff" : ""
    content_tag(:div, day.day, class: classes.join(" "), style: style)
  end

  # A small pill showing the vacation's lifecycle state (coloured dot + label).
  def vacation_status_badge(vacation)
    meta = VACATION_STATUS_META.fetch(vacation.status)
    content_tag :span,
                class: "inline-flex items-center gap-1.5 rounded-full border px-2.5 py-1 text-xs font-medium align-middle",
                style: "border-color: var(--surface-border)" do
      dot = content_tag(:span, "", class: "h-2 w-2 rounded-full", style: "background-color: #{meta[:color]}")
      safe_join([ dot, meta[:label] ])
    end
  end

  # The same lifecycle pill styled for the immersive hero: a glassy `.hero-chip`
  # (so it matches the date chip beside it exactly) with the phase's coloured dot.
  def vacation_status_hero_chip(vacation)
    meta = VACATION_STATUS_META.fetch(vacation.status)
    content_tag :span, class: "hero-chip" do
      dot = content_tag(:span, "", class: "h-2 w-2 rounded-full", style: "background-color: #{meta[:color]}")
      safe_join([ dot, meta[:label] ])
    end
  end
end
