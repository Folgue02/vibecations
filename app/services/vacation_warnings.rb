# Warnings derived from a vacation's data. Add a `check` here to surface a new
# nudge; the category tags it for display (see WarningsHelper).
class VacationWarnings < Warnings
  # A preplan ("idea") trip has no itinerary, stays, or budget yet — even if dates
  # have been locked in — so none of these nudges apply.
  def all
    return [] if @subject.preplan?

    super
  end

  # A trip reads as negatively viewed once at least this many reactions exist
  # (so a couple of grumpy votes can't trigger it) and this share of them are
  # negative. Shown to every participant — the whole group sees how it's going.
  NEGATIVE_MOOD_FLOOR = 3
  NEGATIVE_MOOD_PERCENT = 65
  check(:stays) do |vacation|
    uncovered = vacation.days_without_stay
    next if uncovered.empty?

    n = uncovered.size
    "#{n} #{'night'.pluralize(n)} of the trip #{n == 1 ? 'has' : 'have'} no place to stay booked."
  end

  check(:budget) do |vacation|
    next unless vacation.over_budget?

    over = ActiveSupport::NumberHelper.number_to_currency(vacation.cost - vacation.budget)
    "Planned spending is #{over} over the budget."
  end

  check(:funding) do |vacation|
    next unless vacation.underfunded?

    short = ActiveSupport::NumberHelper.number_to_currency(vacation.budget - vacation.funds)
    target = ActiveSupport::NumberHelper.number_to_currency(vacation.budget)
    "Pledges are #{short} short of the #{target} budget target."
  end

  check(:funding) do |vacation|
    next unless vacation.cost_over_funds?

    over = ActiveSupport::NumberHelper.number_to_currency(vacation.cost - vacation.funds)
    "The plan costs #{over} more than the group has pledged."
  end

  check(:schedule) do |vacation|
    # An activity may end up outside its place's dates after the place's own range
    # is narrowed (creation is blocked); nudge so it can be realigned.
    misaligned = vacation.events.includes(:parent).select(&:misaligned_with_parent?)
    next if misaligned.empty?

    n = misaligned.size
    "#{n} #{n == 1 ? 'activity falls' : 'activities fall'} outside their place's dates."
  end

  check(:dates) do |vacation|
    # Content can fall outside the trip's own dates once those dates are narrowed
    # after the fact (creation is validated against the range).
    out = vacation.events.select(&:outside_vacation_dates?) +
          vacation.stays.select(&:outside_vacation_dates?)
    next if out.empty?

    n = out.size
    "#{n} #{n == 1 ? 'item falls' : 'items fall'} outside the trip's dates — adjust them or widen the trip."
  end

  check(:reactions) do |vacation|
    # Trip-sentiment nudge is based on reactions to the itinerary (events), not
    # accommodation.
    reactions = Reaction.where(reactable_type: "Event", reactable_id: vacation.events.select(:id))
    total = reactions.count
    next if total < NEGATIVE_MOOD_FLOOR

    negative = reactions.where(reaction: Event.reaction_keys_for(:negative)).count
    next unless negative * 100 >= total * NEGATIVE_MOOD_PERCENT

    share = (negative * 100.0 / total).round
    "#{share}% of reactions on this trip are negative — the plan may be worth revisiting."
  end
end
