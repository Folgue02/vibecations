module WarningsHelper
  WARNING_CATEGORIES = {
    stays: { label: "Stays", icon: :home },
    budget: { label: "Budget", icon: :money },
    funding: { label: "Funding", icon: :money },
    reactions: { label: "Reactions", icon: :bolt },
    schedule: { label: "Schedule", icon: :calendar },
    dates: { label: "Trip dates", icon: :calendar }
  }.freeze

  def warning_category_meta(category)
    WARNING_CATEGORIES.fetch(category, { label: category.to_s.humanize, icon: :warning })
  end

  # A red "Outside trip dates" chip with a warning sign and an explanatory hover,
  # shown on an event or stay whose dates fall outside its vacation's range
  # (`outside_vacation_dates?`). Returns nil when the record is in range.
  def out_of_trip_badge(record)
    return unless record.outside_vacation_dates?

    vacation = record.vacation
    range = if vacation.end_date
      "#{vacation.start_date.strftime('%b %-d')} – #{vacation.end_date.strftime('%b %-d, %Y')}"
    else
      "from #{vacation.start_date.strftime('%b %-d, %Y')}"
    end

    tag.span(
      safe_join([ icon(:warning, classes: "h-3.5 w-3.5"), "Outside trip dates" ]),
      class: "suggestion-chip inline-flex items-center gap-1",
      title: "These dates fall outside the trip's range (#{range}). Move it back in range, or widen the trip.",
      style: "color: var(--danger); background-color: color-mix(in srgb, var(--danger) 14%, transparent);"
    )
  end
end
