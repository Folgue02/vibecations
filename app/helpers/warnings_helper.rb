module WarningsHelper
  WARNING_CATEGORIES = {
    stays: { label: "Stays", icon: :home },
    budget: { label: "Budget", icon: :money },
    reactions: { label: "Reactions", icon: :bolt },
    schedule: { label: "Schedule", icon: :calendar },
    dates: { label: "Trip dates", icon: :calendar }
  }.freeze

  def warning_category_meta(category)
    WARNING_CATEGORIES.fetch(category, { label: category.to_s.humanize, icon: :warning })
  end
end
