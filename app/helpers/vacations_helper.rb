module VacationsHelper
  # Label + accent colour for each lifecycle state.
  VACATION_STATUS_META = {
    "planning" => { label: "Planning", color: "#6366f1" },
    "on_course" => { label: "On course", color: "#10b981" },
    "finished" => { label: "Finished", color: "#64748b" }
  }.freeze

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
end
