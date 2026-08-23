# Everything the trip's **Home** panel states, worked out once.
#
# Home reads events, stays, pledges, warnings and messages on one screen, and it
# is the landing tab for every trip visit — so a widget-fetches-its-own-data
# build would multiply an already heavy page (the Finances panel alone measures
# ~112 queries). This object is handed the collections `TripPage#load_trip_page`
# has **already loaded** and derives everything from them in Ruby: cost, funds,
# coverage and suggestions add **no** queries at all. The only ones it issues are
# its own (the chat teaser's last messages), and they are memoised.
#
# It is a read model, not an operation — the same shape as VacationWarnings,
# which is why it lives here rather than in a new directory. It holds no view
# concerns: partials under app/views/vacations/home/ ask it questions.
#
# A trip-page render is covered by a query ceiling — see
# test/integration/trip_home_queries_test.rb. If you add a widget, derive it from
# the loaded arrays; if you truly need a query, batch it here and move the
# ceiling deliberately.
class TripHome
  # How many chat messages the teaser shows, and how many suggestions are named
  # before the card falls back to "and N more".
  CHAT_PREVIEW = 2
  SUGGESTION_PREVIEW = 3

  # How many photos the finished trip's mosaic shows, and how many names a card
  # spells out before it falls back to "and N more".
  PHOTO_PREVIEW = 6
  NAME_PREVIEW = 4

  # Where a preplan proposal's standing is stated: who leads, by how much, and
  # how many are in the running. `leader` is nil while nobody has voted — the
  # kind still has something to say ("3 proposals, no votes yet").
  Standing = Struct.new(:leader, :votes, :margin, :tied_with, :total, keyword_init: true)

  # One person's arrival or departure. `at` is optional — a leg needs a day, its
  # time is theirs to give (see TravelPlan).
  Move = Struct.new(:user, :kind, :on, :at, keyword_init: true)

  # One thing the Map tab can draw: what it is, where, and **the window of time it
  # occupies**. The map filters by overlap, so every kind has to be reduced to one
  # honest interval — see #map_points, which is the only place that reduction
  # happens. `subject` is the record itself, so callers can build their own links
  # and marker payloads without a second lookup.
  MapPoint = Struct.new(:subject, :kind, :name, :from, :to, :lat, :lng, keyword_init: true)

  attr_reader :vacation, :user, :events, :stays, :pledges, :warnings, :travel_plans,
              :date_proposals, :visions, :participants, :memberships, :today, :now

  # Every collection is passed in already loaded. `warnings` is the same
  # VacationWarnings instance the hero's count uses, so its checks run once.
  # `today` / `now` are injectable so a test can stand somewhere in the trip
  # without moving the clock.
  def initialize(vacation:, user:, warnings:, events: [], stays: [], pledges: [],
                 travel_plans: [], date_proposals: [], visions: [],
                 participants: [], memberships: [],
                 conversation: nil, chat_unread: {}, chat_posted: false,
                 today: Date.current, now: Time.current)
    @vacation = vacation
    @user = user
    @warnings = warnings
    @events = events.to_a
    @stays = stays.to_a
    @pledges = pledges.to_a
    @travel_plans = travel_plans.to_a
    @date_proposals = date_proposals.to_a
    @visions = visions.to_a
    @participants = participants.to_a
    @memberships = memberships.to_a
    @conversation = conversation
    @chat_unread = chat_unread || {}
    @chat_posted = chat_posted
    @today = today
    @now = now
  end

  # ---- Pace -------------------------------------------------------------
  # The hero's countdown chip: a countdown while planning, a position in the
  # trip while it runs. Preplan has no dates to pace against and a finished trip
  # has nowhere left to go, so both state nothing.

  def days_to_go
    return nil unless vacation.planning? && vacation.start_date.present?

    (vacation.start_date - today).to_i
  end

  # Which day of the trip today is, 1-based, while it's on course. Clamped to
  # the span so a trip still running past its end date doesn't say "day 12 of 8".
  def day_of_trip
    return nil unless vacation.on_course? && vacation.start_date.present?

    [ (today - vacation.start_date).to_i + 1, 1 ].max
  end

  def pace_label
    return on_course_pace if vacation.on_course?

    days = days_to_go
    return nil if days.nil?
    return "Starts today" if days.zero?
    return "Start date passed" if days.negative?

    "#{days} #{'day'.pluralize(days)} to go"
  end

  # ---- Money ------------------------------------------------------------
  # Cost and funds re-derived from the loaded associations. Vacation#cost and
  # #funds ask the database every time they're called, and Home would call them
  # several times over.

  def cost
    @cost ||= cost_lines_total + stays_total
  end

  def funds
    @funds ||= pledges.sum { |pledge| pledge.amount || 0 }
  end

  def budget
    vacation.budget
  end

  def target?
    vacation.budget_set?
  end

  def pledged?
    funds.positive?
  end

  def over_target?
    target? && cost > budget
  end

  # The money bar's axis runs to whichever of cost / target / pledged is
  # largest, so an overshooting plan pushes the target mark inward instead of
  # pinning it at the end.
  def money_axis_max
    [ cost, budget || 0, funds ].max
  end

  # Where a figure sits on that axis, 0–100.
  def axis_pct(value)
    max = money_axis_max
    return 0.0 if max <= 0

    (value.to_f / max.to_f * 100).round(1)
  end

  # Nothing to draw an axis against.
  def money_bar?
    money_axis_max.positive?
  end

  # ---- Plan coverage ----------------------------------------------------

  # Trip nights (the check-out day excluded) no confirmed stay covers. Empty for
  # an open-ended trip — there is no last night to measure against.
  def uncovered_nights
    @uncovered_nights ||= begin
      if dated_range.nil?
        []
      else
        covered = stays.select(&:confirmed?)
                       .flat_map { |stay| (stay.start_date...stay.end_date).to_a }
                       .to_set
        (vacation.start_date...vacation.end_date).reject { |night| covered.include?(night) }
      end
    end
  end

  # Trip days with nothing on them. Any confirmed, dated item counts — a place on
  # the itinerary is something planned for that day, so excluding places would
  # make this line disagree with what the Events tab shows for the same day.
  def empty_days
    @empty_days ||= begin
      if dated_range.nil?
        []
      else
        busy = events.select { |e| e.confirmed? && e.starts_at.present? }
                     .flat_map { |e| (e.starts_at.to_date..(e.ends_at || e.starts_at).to_date).to_a }
                     .to_set
        dated_range.reject { |day| busy.include?(day) }
      end
    end
  end

  def coverage_known?
    !dated_range.nil?
  end

  def fully_covered?
    coverage_known? && uncovered_nights.empty? && empty_days.empty?
  end

  # ---- The coverage strip -----------------------------------------------
  # The same two facts the summary line states, drawn per day: a night bar (the
  # night *starting* that day) and an activity block. Both are derived from one
  # pass over the loaded stays and events — never per day, so a 60-day trip
  # costs the same walk as an 8-day one.

  # One column of the strip. `night` is :covered / :uncovered / :none (the last
  # day of the trip needs no night, exactly as uncovered_nights counts it),
  # `stay` the confirmed stay covering it, `items` everything confirmed and
  # dated that falls on the day, and `column` the grid track it occupies —
  # which is not the day number once week spacers are in play.
  # The calendar facts every day strip needs, whatever it draws on top. Both the
  # coverage strip and the Map tab's scrubber lay out from these, so a month seam
  # or a weekend can't mean one thing in one place and another elsewhere — see
  # DESIGN_SYSTEM's day-strip language.
  StripDay = Struct.new(:date, :number, :column, :weekday, :weekend, :month_start, :today,
                        keyword_init: true) do
    def weekend? = weekend
    def month_start? = month_start
    def today? = today

    # The days whose number survives when a strip is too dense to number them
    # all. Enough to count from without a scrollbar: the 1st, every Monday, and
    # today. A strip may thin its numbers, but never drop them entirely.
    def anchor? = month_start? || today? || date.monday?
  end

  # A coverage day is a StripDay with the coverage payload on it: the night's
  # stay, and what is planned.
  CoverageDay = Struct.new(:date, :number, :night, :stay, :items, :column, :weekday, :weekend,
                           :month_start, :today, :anchor, keyword_init: true) do
    def weekend? = weekend
    def month_start? = month_start
    def today? = today
    def anchor? = anchor
  end

  # Where the three densities change over, in trip days. Chosen against a 390px
  # phone, which is the width that runs out first: twelve columns still carry a
  # day number at a readable size, twenty carry one only with tighter gaps and a
  # shorter block, and past that the numbers have to go.
  COVERAGE_TIGHT = 13
  COVERAGE_DENSE = 21

  # How many dots a busy day shows before it stops counting. The dots say
  # "roughly how much", not how many — the panel says how many.
  COVERAGE_DOTS = 3

  # The air that opens between weeks at the dense density, as a grid track.
  COVERAGE_WEEK_GAP = "0.28rem"

  # The calendar spine: one entry per day of the trip, with no payload on it.
  # Empty for an undated or open-ended trip — there is no span to lay out.
  def strip_days
    @strip_days ||= dated_range.nil? ? [] : build_strip_days
  end

  # Month runs over strip_days, as plain day counts. The coverage strip needs grid
  # coordinates instead (it opens spacer tracks between weeks) — that is
  # #coverage_months. This one is for a strip that just lays days out in order.
  # Month runs over strip_days, in the strip's own column coordinates so a rail
  # can span exactly its own days. The coverage strip needs a different set
  # (it opens spacer tracks between weeks) — that is #coverage_months.
  def strip_months
    @strip_months ||= strip_days
      .chunk_while { |a, b| a.date.month == b.date.month && a.date.year == b.date.year }
      .map do |days|
        { label: days.first.date.strftime("%b").upcase, days: days.size,
          from: days.first.column, to: days.last.column + 1 }
      end
  end

  def coverage_days
    @coverage_days ||= dated_range.nil? ? [] : build_coverage_days
  end

  # Nothing to draw: an undated or open-ended trip has no span to lay out.
  def coverage_strip?
    coverage_days.any?
  end

  def coverage_density
    days = coverage_days.size
    return :dense if days >= COVERAGE_DENSE
    return :tight if days >= COVERAGE_TIGHT

    :roomy
  end

  # Only the dense strip breaks weeks apart and rules the months beneath — at
  # the other two the columns are wide enough to read as days on their own.
  def coverage_weeks?
    coverage_density == :dense
  end

  # The strip's grid-template-columns. Every day is an equal fraction; at the
  # dense density a fixed spacer track is inserted after each Sunday, which is
  # what lets the month rule below share this grid and line up exactly.
  # `--cov-cell` is the per-density floor, set in CSS. Below it the tracks stop
  # dividing the width and the strip scrolls instead: a 35-day trip that fits by
  # squeezing every column to 13px is a texture, not something you can read a
  # night off.
  COVERAGE_TRACK = "minmax(var(--cov-cell), 1fr)".freeze

  def coverage_columns
    return "repeat(#{coverage_days.size}, #{COVERAGE_TRACK})" unless coverage_weeks?

    coverage_days.each_with_object([]) do |day, tracks|
      tracks << COVERAGE_TRACK
      tracks << COVERAGE_WEEK_GAP if week_break?(day)
    end.join(" ")
  end

  # The month rule beneath a dense strip, in the same grid's track coordinates:
  # `from`...`to` is a grid-column span, so a month always covers exactly its
  # own days and the spacers between them.
  def coverage_months
    @coverage_months ||= begin
      chunks = coverage_days.chunk_while { |a, b| a.date.month == b.date.month && a.date.year == b.date.year }.to_a
      chunks.each_with_index.map do |days, index|
        # A month runs up to where the *next* one begins, not to one past its own
        # last day: a month that ends on a Sunday is followed by a week spacer,
        # and stopping short of it left a visible break in the rule at some month
        # boundaries and not others, depending on the weekday.
        following = chunks[index + 1]&.first&.column
        { label: days.first.date.strftime("%b"), from: days.first.column,
          to: following || days.last.column + 1, days: days.size }
      end
    end
  end

  # How many items a day's panel lists before it defers to the Events tab. Also
  # what stops page weight running away: every day's list is rendered twice (Home
  # and Events) even though at most one is ever shown, so an unbounded list on a
  # long trip full of trip-spanning places is measured in megabytes of HTML.
  COVERAGE_ITEMS = 6

  def coverage_listed(day)
    day.items.first(COVERAGE_ITEMS)
  end

  def coverage_unlisted(day)
    [ day.items.size - COVERAGE_ITEMS, 0 ].max
  end

  # How many dots the activity block shows: at most COVERAGE_DOTS.
  def coverage_dots(day)
    [ day.items.size, COVERAGE_DOTS ].min
  end

  # How the panel times one of a day's items. A place or an all-day activity has
  # no clock position on the day, so it says so rather than printing 00:00.
  def coverage_time_label(event)
    return "All day" if event.all_day? || event.starts_at.blank?

    event.starts_at.strftime("%H:%M")
  end

  # ---- Suggestions ------------------------------------------------------

  # True when the reader is the one suggestions are waiting on.
  # Memoised: manages_events? goes through Vacation#role_of, which queries for
  # anyone who isn't the author, and several callers ask this on one render.
  def approver?
    return @approver if defined?(@approver)

    @approver = vacation.manages_events?(user)
  end

  # What the reader's Suggestions card is about: everything awaiting them if
  # they approve, otherwise their own proposals awaiting someone else.
  def suggestions
    @suggestions ||= begin
      pending = events.select(&:suggested?) + stays.select(&:suggested?)
      pending = pending.select { |item| item.suggested_by_id == user&.id } unless approver?
      pending.sort_by { |item| item.created_at || Time.current }
    end
  end

  def suggestions?
    suggestions.any?
  end

  # The tab a suggestion lives on, so the card opens where they can be acted on.
  # The tab that holds the suggestions this card actually names. `suggestions` is
  # already ordered, so following the first one means the link always lands on a
  # tab where the top row is visible — picking "events if any are events" sent
  # you to Events on a card whose only listed row was a stay.
  def suggestions_tab
    suggestions.first.is_a?(Stay) ? "stays" : "events"
  end

  # ---- Chat -------------------------------------------------------------

  # The tail of the general channel, oldest first. System log lines are left out
  # for the same reason they never mark a channel unread: they're a record of
  # what happened, not something anyone said.
  def recent_messages
    @recent_messages ||= if @conversation.nil?
      []
    else
      @conversation.messages
                   .where(system: false)
                   .includes(:user, message_references: :referenceable)
                   .order(created_at: :desc, id: :desc)
                   .limit(CHAT_PREVIEW)
                   .to_a
                   .reverse
    end
  end

  # Every channel's unread total — the same number the Chat nav row badges.
  def unread_count
    @chat_unread.values.sum
  end

  # Whether this reader has ever said anything in the general channel. Handed
  # in rather than derived: the messages aren't loaded, and asking here would
  # break the rule the rest of this object keeps. TripPage resolves it with one
  # `exists?`, in the one phase whose guidance asks (see #guidance).
  def posted_in_chat?
    @chat_posted
  end

  # ---- Guidance ---------------------------------------------------------

  # "What you can do": what *this person* hasn't tried yet, as opposed to what's
  # wrong with the trip (that's `warnings`). Its own object because the two have
  # different lifecycles — see TripGuidance.
  def guidance
    @guidance ||= TripGuidance.new(self)
  end

  # ---- Preplan: who we're waiting on ------------------------------------
  # Vote is single-choice per user per *kind* per trip (see Votable), so "who
  # hasn't voted" is participants minus the people who hold a vote on any
  # proposal of that kind. A kind nobody has proposed anything for isn't a
  # question yet, so nobody is waited on for it.

  def awaiting_dates
    @awaiting_dates ||= awaiting(date_proposals)
  end

  def awaiting_vision
    @awaiting_vision ||= awaiting(visions)
  end

  # Everyone we're waiting on, for either question — the card's headline count.
  # Someone who has voted on neither is one person, not two.
  def awaiting_people
    awaiting_dates | awaiting_vision
  end

  def waiting_on_anyone?
    awaiting_people.any?
  end

  # Nothing has been put forward at all — the trip's first hour.
  def proposals?
    date_proposals.any? || visions.any?
  end

  # The front-runner of each kind, with its margin over the runner-up.
  def date_standing
    @date_standing ||= standing(date_proposals)
  end

  def vision_standing
    @vision_standing ||= standing(visions)
  end

  # ---- Members ----------------------------------------------------------

  def participant_count
    participants.size
  end

  # Invitations sent but not yet accepted. They read differently from members:
  # nobody has said yes yet, so they don't count toward the roster.
  def pending_invitations
    @pending_invitations ||= memberships.select(&:pending?)
  end

  # :author / :guide / :tourist for anyone on the trip, derived from the loaded
  # memberships rather than Vacation#role_of, which queries per call.
  def role_of(person)
    return :author if person.id == vacation.author_id

    memberships.find { |m| m.accepted? && m.user_id == person.id }&.role&.to_sym
  end

  # ---- On course --------------------------------------------------------

  # Today's activities, all-day ones first and the rest in time order. Places
  # are left out: a place is a container spanning days, so it would sit at the
  # top of every day saying nothing about what is happening on this one.
  # What is on today — the whole day, including what has already happened, because
  # this is the day's plan and not just the rest of it.
  #
  # The exception is something that began *yesterday* and ran past midnight: if
  # it has finished it isn't on today at all (and printing its start time reads
  # as tonight), and if it is still running it belongs at the top, where the day
  # picks up, timed by when it ends — see the view.
  def today_activities
    @today_activities ||= scheduled_activities
                          .select { |e| e.occurs_between?(today, today) }
                          .reject { |e| carried_over?(e) && ended?(e) }
                          .sort_by { |e| [ e.all_day? ? 0 : 1, carried_over?(e) ? 0 : 1, e.starts_at ] }
  end

  # How the Today card times a row: "until <end>" for something still running
  # from before today, its start time otherwise.
  def today_time_label(event)
    return "All day" if event.all_day?
    return event.starts_at.strftime("%H:%M") unless carried_over?(event)

    finish = event_end(event)
    finish ? "until #{finish.strftime('%H:%M')}" : "since #{event.starts_at.strftime('%H:%M')}"
  end

  # Running since before today — the view times these by when they end, because
  # printing a start time from yesterday reads as tonight.
  def carried_over?(event)
    event.starts_at.present? && event.starts_at.to_date < today
  end

  def ended?(event)
    (finish = event_end(event)) && finish < now
  end

  # What's underway: the activity that has started, hasn't ended, and started
  # most recently. See event_end for how an open-ended item is bounded — this
  # card is the loudest thing on the page, so it must not claim something is
  # happening once it plainly isn't. All-day items are never "right now"; they
  # belong to Today.
  def right_now
    @right_now ||= today_activities.reject(&:all_day?)
                                   .select { |e| e.starts_at <= now && event_end(e) >= now }
                                   .max_by(&:starts_at)
  end

  # Who lands or leaves today or tomorrow, in the order it happens.
  def travel_moves
    @travel_moves ||= travel_plans.flat_map { |plan| plan_moves(plan) }
                                  .select { |move| [ today, today + 1 ].include?(move.on) }
                                  .sort_by { |move| [ move.on, move.at || Time.zone.at(0) ] }
  end

  # The confirmed stay covering tonight — checked in today or earlier, checking
  # out tomorrow or later. Nil is the loud case, not a quiet one: a night with
  # nowhere to sleep is the most important thing on the screen.
  def tonight_stay
    @tonight_stay ||= stays.select(&:confirmed?)
                           .find { |s| s.start_date <= today && s.end_date > today }
  end

  # ---- Finished ---------------------------------------------------------

  # Reactions can be switched off per trip, and then nothing reaction-shaped is
  # stated at all — old rows may exist, but the trip has said it doesn't want
  # them. (Reading them where they're on is fine even though Event#reactable? is
  # false once the trip is finished; that rule governs *adding* one.)
  def reactions?
    vacation.reactions_enabled?
  end

  # The best-loved item: the itinerary entry with the best reaction balance
  # (positives minus negatives), tie-broken by the number of positives and then
  # by when it happened. Ranked on balance rather than raw positives so a
  # divisive crowd-pleaser doesn't beat something everyone simply liked. Nil
  # unless something is actually net-positive.
  def best_loved
    return nil unless reactions?

    @best_loved ||= reacted_events.max_by { |e| [ balance(e), positives(e), -sort_key(e) ] }
                                  &.then { |e| balance(e).positive? ? e : nil }
  end

  def best_loved_positive = best_loved ? positives(best_loved) : 0
  def best_loved_negative = best_loved ? negatives(best_loved) : 0

  # Other items sharing the winner's balance *and* its positive count — a tie
  # the tie-break resolved silently, worth naming rather than hiding.
  def best_loved_ties
    return 0 if best_loved.nil?

    reacted_events.count do |e|
      e != best_loved && balance(e) == balance(best_loved) && positives(e) == positives(best_loved)
    end
  end

  # Every reaction left on the trip's itinerary and stays — the totals card's
  # "reactions" figure.
  def reaction_total
    return 0 unless reactions?

    @reaction_total ||= (events + stays).sum { |item| item.reactions.size }
  end

  # The stays' photos, cover first, for the finished trip's mosaic. Attachments,
  # not stays: the mosaic is about the pictures.
  def photos
    @photos ||= stays.flat_map { |stay| ([ stay.cover_photo ] if stay.cover_photo.attached?).to_a + stay.photos.to_a }
  end

  def photos?
    photos.any?
  end

  # ---- Totals -----------------------------------------------------------

  def activity_count = events.count { |e| e.confirmed? && e.activity? }
  def place_count = events.count { |e| e.confirmed? && e.place? }
  def confirmed_stays = @confirmed_stays ||= stays.select(&:confirmed?)
  def stay_count = confirmed_stays.size
  def nights = confirmed_stays.sum(&:nights)

  # Days the trip spans. Vacation#length_in_days falls back to the events
  # association — which queries — when there's no end date, so this derives the
  # same answer from the loaded ones.
  def trip_days
    return nil if vacation.start_date.blank?

    finish = vacation.end_date || events.filter_map { |e| event_end(e)&.to_date }.max
    return nil if finish.nil?

    (finish - vacation.start_date).to_i + 1
  end

  # Planned spend split across everyone on the trip.
  def per_person
    return 0 if participant_count.zero?

    (cost / participant_count).round(2)
  end

  # How many days someone was there, from the travel plan they shared. Blank
  # (nil) only for someone who never answered — answering *either* leg counts,
  # and the missing end is taken from the trip: an arrival with no departure runs
  # to the trip's end, a departure with no arrival from the trip's start. Both
  # are the day they'd otherwise have had to type twice, and treating one as
  # shared while the other reads as nothing was an asymmetry, not a rule.
  #
  # Someone who isn't travelling on a leg lands in exactly that case: "I'm already
  # there" leaves no arrival date, so their stay runs from the trip's own start —
  # which is the right answer, not a fallback.
  def days_for(person)
    plan = travel_plans.find { |t| t.user_id == person.id }
    return nil if plan.nil? || !plan.answered?

    start = plan.arrival_on || vacation.start_date
    finish = plan.departure_on || vacation.end_date
    return nil if start.nil? || finish.nil? || finish < start

    (finish - start).to_i + 1
  end

  # Everything the Map tab can plot or list, each reduced to one interval so the
  # date filter can ask a single question of all four kinds: does this overlap the
  # range? Points with no coordinates are **included** — the list admits them as
  # "in range, but nowhere to draw", which is the difference between a filter you
  # trust and one that quietly loses things.
  #
  # An activity's end comes from #event_end, the same rule Home uses. That rule is
  # contextual (an open-ended activity runs until the next one starts), so reusing
  # it is what keeps the map from disagreeing with the itinerary it describes.
  def map_points
    @map_points ||= [ *event_points, *stay_points, *travel_points ]
  end

  private

  # Places and activities both reduce through #event_end — a place is simply an
  # all-day event, and that rule already knows it. One path, so the map cannot
  # disagree with the itinerary about when something is happening.
  def event_points
    events.select { |e| e.confirmed? && e.starts_at.present? }.map do |event|
      MapPoint.new(subject: event, kind: event.place? ? :place : :activity, name: event.name,
                   from: event.starts_at, to: event_end(event) || event.starts_at,
                   lat: event.latitude, lng: event.longitude)
    end
  end

  def stay_points
    stays.select { |s| s.confirmed? && s.start_date.present? }.map do |stay|
      MapPoint.new(subject: stay, kind: :stay, name: stay.name,
                   from: stay.start_date.beginning_of_day,
                   to: (stay.end_date || stay.start_date).end_of_day,
                   lat: stay.latitude, lng: stay.longitude)
    end
  end

  # A leg is a moment, not a span. With no time given it sits at midnight — the
  # same assumption the filter's own time fields default to.
  def travel_points
    travel_plans.flat_map do |plan|
      %i[arrival departure].filter_map do |leg|
        on = plan.public_send(:"#{leg}_on")
        next if on.blank?

        at = plan.public_send(:"#{leg}_time")
        moment = at ? on.in_time_zone.change(hour: at.hour, min: at.min) : on.beginning_of_day
        MapPoint.new(subject: plan, kind: leg, name: travel_point_name(plan, leg),
                     from: moment, to: moment,
                     lat: plan.public_send(:"#{leg}_latitude"),
                     lng: plan.public_send(:"#{leg}_longitude"))
      end
    end
  end

  def travel_point_name(plan, leg)
    "#{plan.user.display_name} #{leg == :arrival ? 'arrives' : 'leaves'}"
  end

  # The trip's inclusive day range, or nil when it can't be known (no end date).
  def dated_range
    return nil if vacation.start_date.blank? || vacation.end_date.blank?

    @dated_range ||= (vacation.start_date..vacation.end_date)
  end

  # ---- The coverage strip, built once ------------------------------------

  # Both tracks come from one pass over stays and one over events, indexed by
  # date. Nothing here loops over days *and* items: a 60-day trip walks the
  # itinerary exactly once, same as an 8-day one.
  # Weekday initials, Sunday-first to match Date#wday. One letter is all a cell
  # that width can hold, and it is what makes a weekend legible without colour.
  WEEKDAY_LETTERS = %w[S M T W T F S].freeze

  def build_strip_days
    dated_range.each_with_index.map do |date, i|
      StripDay.new(date: date, number: i + 1, column: i + 1,
                   weekday: WEEKDAY_LETTERS[date.wday],
                   weekend: date.saturday? || date.sunday?,
                   # A month start is only a seam *inside* the strip: the first
                   # day of the trip opens it, and needs no break before it.
                   month_start: i.positive? && date.day == 1,
                   today: date == today)
    end
  end

  def build_coverage_days
    covered = covered_nights
    items = items_by_day
    last = vacation.end_date

    days = strip_days.map do |strip|
      date = strip.date
      CoverageDay.new(date: date, number: strip.number, stay: covered[date],
                      night: (date == last ? :none : (covered.key?(date) ? :covered : :uncovered)),
                      items: items[date] || [], column: strip.column,
                      weekday: strip.weekday, weekend: strip.weekend,
                      month_start: strip.month_start, today: strip.today, anchor: strip.anchor?)
    end
    place_coverage_columns(days)
    days
  end

  # Which grid track each day sits in. Identical to its position until week
  # spacers are inserted, after which every day past a Sunday shifts along one.
  def place_coverage_columns(days)
    return days if days.size < COVERAGE_DENSE

    track = 1
    days.each_with_index do |day, i|
      day.column = track
      track += 1
      track += 1 if day.date.sunday? && i < days.size - 1
    end
    days
  end

  def week_break?(day)
    day.date.sunday? && day.number < coverage_days.size
  end

  # The confirmed stay covering each night of the trip, first one wins. Clamped
  # to the trip: a stay that starts before it or runs past its end covers only
  # the nights the strip actually draws, and can't cost an unbounded walk.
  def covered_nights
    finish = vacation.end_date
    stays.select(&:confirmed?).each_with_object({}) do |stay, index|
      from = [ stay.start_date, vacation.start_date ].max
      to = [ stay.end_date, finish ].min

      # (from...to) is already empty when they cross, so a stay entirely outside
      # the trip simply contributes nothing. Half-open, as uncovered_nights
      # counts: check-out night belongs to wherever they sleep next.
      (from...to).each { |night| index[night] ||= stay }
    end
  end

  # Everything confirmed and dated, per day it falls on — the same set
  # #empty_days counts, places included, so the strip and the sentence above it
  # can never disagree. All-day items head a day; the rest run in time order.
  def items_by_day
    index = Hash.new { |hash, key| hash[key] = [] }
    events.each do |event|
      next unless event.confirmed? && event.starts_at.present?

      from = [ event.starts_at.to_date, vacation.start_date ].max
      to = [ (event.ends_at || event.starts_at).to_date, vacation.end_date ].min
      next if to < from

      (from..to).each { |date| index[date] << event }
    end
    index.each_value { |list| list.sort_by! { |e| [ e.all_day? ? 0 : 1, e.starts_at, e.id || 0 ] } }
    index
  end

  # Mirrors Vacation#counted_cost_lines, but off the loaded events: a tourist's
  # unapproved suggestion never moves the numbers, the trip's own general lines
  # always do.
  def cost_lines_total
    lines = vacation.cost_lines.to_a + events.select(&:confirmed?).flat_map(&:cost_lines)
    lines.sum { |line| line.amount || 0 }
  end

  def stays_total
    stays.select(&:confirmed?).sum(&:total_cost)
  end

  # "Day 3 of 8" while the trip runs — or just "Day 3" when it's open-ended.
  def on_course_pace
    day = day_of_trip
    return nil if day.nil?

    total = trip_days
    total && day <= total ? "Day #{day} of #{total}" : "Day #{day}"
  end

  # Participants with no vote of this kind. Nobody is waiting on a question that
  # hasn't been asked, so an empty field waits on no one.
  def awaiting(proposals)
    return [] if proposals.empty?

    voted = proposals.flat_map { |p| p.votes.map(&:user_id) }.to_set
    participants.reject { |person| voted.include?(person.id) }
  end

  # Who leads this field and by how much. `margin` is over the best proposal
  # that isn't tied with the leader, so a two-way tie has a margin of 0 and says
  # so through `tied_with`.
  def standing(proposals)
    return nil if proposals.empty?

    top = proposals.map(&:vote_count).max
    return Standing.new(leader: nil, votes: 0, margin: 0, tied_with: 0, total: proposals.size) if top.zero?

    leaders = proposals.select { |p| p.vote_count == top }
    runner_up = proposals.reject { |p| p.vote_count == top }.map(&:vote_count).max || 0
    margin = leaders.one? ? top - runner_up : 0
    Standing.new(leader: leaders.first, votes: top, margin: margin,
                 tied_with: leaders.size - 1, total: proposals.size)
  end

  # Both legs of one person's travel plan, as Moves.
  def plan_moves(plan)
    moves = []
    moves << Move.new(user: plan.user, kind: :arrival, on: plan.arrival_on, at: plan.arrival_time) if plan.arrival?
    moves << Move.new(user: plan.user, kind: :departure, on: plan.departure_on, at: plan.departure_time) if plan.departure?
    moves
  end

  def scheduled_activities
    events.select { |e| e.confirmed? && e.activity? && e.starts_at.present? }
  end

  # How long an open-ended event is assumed to run once nothing else follows it.
  # The app never asks for a duration, so something has to be assumed — but it
  # must be short enough that "Right now" can't claim a 09:00 item is underway at
  # 23:30. Three hours is about the length of the activities people actually log.
  OPEN_ENDED_RUN = 3.hours

  # When an event is over. An all-day event runs to the end of its last day. A
  # timed one with no end runs until whichever comes first: the next scheduled
  # item starting (by then it is over in practice) or OPEN_ENDED_RUN elapsing.
  # Both bounds are ceilings — taking the later of the two would let a next item
  # eight hours away stretch the window it was supposed to cap.
  def event_end(event)
    return nil if event.starts_at.blank?
    return event.ends_at if event.ends_at.present? && !event.all_day?
    return (event.ends_at || event.starts_at).to_date.end_of_day if event.all_day?

    [ next_start_after(event), event.starts_at + OPEN_ENDED_RUN ].compact.min
  end

  # The start of the next timed item after this one, if any.
  def next_start_after(event)
    scheduled_activities.reject(&:all_day?)
                        .map(&:starts_at)
                        .select { |at| at > event.starts_at }
                        .min
  end

  def reacted_events
    @reacted_events ||= events.select { |e| e.confirmed? && e.reactions.any? }
  end

  def positives(event) = event.reaction_count(:positive)
  def negatives(event) = event.reaction_count(:negative)
  def balance(event) = positives(event) - negatives(event)

  # Deterministic tie-break: what happened first wins. Unscheduled items sort
  # last so a dated one is preferred.
  def sort_key(event)
    event.starts_at&.to_i || Float::INFINITY
  end
end
