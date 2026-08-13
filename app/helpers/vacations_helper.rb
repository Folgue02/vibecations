module VacationsHelper
  # Label + accent colour for each lifecycle state.
  VACATION_STATUS_META = {
    "preplan" => { label: "Idea", color: "#f59e0b" },
    "planning" => { label: "Planning", color: "#6366f1" },
    "on_course" => { label: "On course", color: "#10b981" },
    "finished" => { label: "Finished", color: "#64748b" }
  }.freeze

  # Two mini month calendars (start month + end month, de-duped) with the range
  # highlighted — the visual for a date proposal.
  def date_range_calendars(from, to)
    months = [ from.beginning_of_month ]
    months << to.beginning_of_month unless to.beginning_of_month == from.beginning_of_month
    safe_join(months.map { |m| month_calendar(m, from, to) })
  end

  def month_calendar(month, from, to)
    cells = (month.beginning_of_month.beginning_of_week(:sunday)..month.end_of_month.end_of_week(:sunday)).to_a
    content_tag :div, class: "text-[11px] w-44" do
      head = content_tag(:div, month.strftime("%B %Y"), class: "font-semibold text-center mb-1")
      dow = content_tag(:div, class: "grid grid-cols-7 text-app-muted mb-0.5") do
        safe_join(%w[S M T W T F S].map { |d| content_tag(:div, d, class: "text-center") })
      end
      grid = content_tag(:div, class: "grid grid-cols-7 gap-0.5") do
        safe_join(cells.map { |day| calendar_cell(day, month, from, to) })
      end
      safe_join([ head, dow, grid ])
    end
  end

  def calendar_cell(day, month, from, to)
    in_month = day.month == month.month
    highlighted = in_month && day.between?(from, to)
    classes = [ "text-center rounded py-0.5" ]
    classes << "opacity-30" unless in_month
    style = highlighted ? "background-color: var(--accent); color: #fff" : ""
    content_tag(:div, day.day, class: classes.join(" "), style: style)
  end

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
