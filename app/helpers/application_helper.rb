module ApplicationHelper
  THEME_META = {
    "light" => { label: "Light", description: "Clean and bright" },
    "dark" => { label: "Dark", description: "Easy on the eyes" },
    "sakura" => { label: "Sakura", description: "Soft pink blossoms" },
    "dark_sakura" => { label: "Dark Sakura", description: "Blossoms at midnight" },
    "tropical" => { label: "Tropical", description: "Deep jungle greens" },
    "deep_sea" => { label: "Deep Sea", description: "Calm ocean blues" }
  }.freeze

  def theme_label(theme)
    THEME_META.dig(theme, :label) || theme.to_s.humanize
  end

  def theme_description(theme)
    THEME_META.dig(theme, :description)
  end
end
