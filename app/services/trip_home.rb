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

  attr_reader :vacation, :user, :events, :stays, :pledges, :warnings

  # Every collection is passed in already loaded. `warnings` is the same
  # VacationWarnings instance the hero's count uses, so its checks run once.
  def initialize(vacation:, user:, warnings:, events: [], stays: [], pledges: [],
                 conversation: nil, chat_unread: {})
    @vacation = vacation
    @user = user
    @warnings = warnings
    @events = events.to_a
    @stays = stays.to_a
    @pledges = pledges.to_a
    @conversation = conversation
    @chat_unread = chat_unread || {}
  end

  # ---- Pace -------------------------------------------------------------
  # The hero's countdown chip. Planning only for now; the other phases get
  # their own wording with their widgets (stage 2b).

  def days_to_go
    return nil unless vacation.planning? && vacation.start_date.present?

    (vacation.start_date - Date.current).to_i
  end

  def pace_label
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
end
