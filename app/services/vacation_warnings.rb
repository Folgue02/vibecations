# Warnings derived from a vacation's data. Add a `check` here to surface a new
# nudge; the category tags it for display (see WarningsHelper).
class VacationWarnings < Warnings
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
end
