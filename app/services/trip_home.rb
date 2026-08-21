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

  attr_reader :vacation, :user, :events, :stays, :pledges, :warnings, :travel_plans,
              :date_proposals, :visions, :participants, :memberships, :today, :now

  # Every collection is passed in already loaded. `warnings` is the same
  # VacationWarnings instance the hero's count uses, so its checks run once.
  # `today` / `now` are injectable so a test can stand somewhere in the trip
  # without moving the clock.
  def initialize(vacation:, user:, warnings:, events: [], stays: [], pledges: [],
                 travel_plans: [], date_proposals: [], visions: [],
                 participants: [], memberships: [],
                 conversation: nil, chat_unread: {}, today: Date.current, now: Time.current)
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

  # ---- Suggestions ------------------------------------------------------

  # True when the reader is the one suggestions are waiting on.
  def approver?
    vacation.manages_events?(user)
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
  # (nil) only for someone who never shared one — sharing *either* leg counts,
  # and the missing end is taken from the trip: an arrival with no departure runs
  # to the trip's end, a departure with no arrival from the trip's start. Both
  # are the day they'd otherwise have had to type twice, and treating one as
  # shared while the other reads as nothing was an asymmetry, not a rule.
  def days_for(person)
    plan = travel_plans.find { |t| t.user_id == person.id }
    return nil if plan.nil? || !plan.any_leg?

    start = plan.arrival_on || vacation.start_date
    finish = plan.departure_on || vacation.end_date
    return nil if start.nil? || finish.nil? || finish < start

    (finish - start).to_i + 1
  end

  private

  # The trip's inclusive day range, or nil when it can't be known (no end date).
  def dated_range
    return nil if vacation.start_date.blank? || vacation.end_date.blank?

    @dated_range ||= (vacation.start_date..vacation.end_date)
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
