# Warnings derived from a vacation's data. Add a `check` here to surface a new
# nudge; the category tags it for display (see WarningsHelper).
class VacationWarnings < Warnings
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

    over = ActiveSupport::NumberHelper.number_to_currency(vacation.planned_total - vacation.budget)
    "Planned spending is #{over} over the budget."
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
