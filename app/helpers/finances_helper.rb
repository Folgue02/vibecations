module FinancesHelper
  # Distinct colours for the by-category donut. A data-visualisation palette, not
  # theme chrome — the one sanctioned place for fixed hues (wedges need to stay
  # distinguishable from one another regardless of theme).
  CATEGORY_COLORS = {
    transport: "#6366f1", food: "#f59e0b", drinks: "#ec4899", lodging: "#10b981",
    tickets: "#0ea5e9", shopping: "#8b5cf6", misc: "#64748b"
  }.freeze
  CATEGORY_LABELS = {
    transport: "Transport", food: "Food", drinks: "Drinks", lodging: "Lodging",
    tickets: "Tickets", shopping: "Shopping", misc: "Other"
  }.freeze
  REMAINING_COLOR = "rgba(130,130,130,0.28)".freeze

  def cost_category_label(category)
    CATEGORY_LABELS[category.to_sym] || category.to_s.humanize
  end

  # [label, key] pairs for a category <select>, in the enum's declared order.
  def cost_category_options
    CostLine.categories.keys.map { |key| [ CATEGORY_LABELS[key.to_sym], key ] }
  end

  # The spend breakdown as {label, amount, color}, grouped by category. Confirmed
  # stays fold into the lodging category alongside any lodging cost lines.
  def finance_slices(vacation)
    totals = Hash.new(0)
    vacation.counted_cost_lines.each { |line| totals[line.category.to_sym] += line.amount }
    stays = vacation.stays_total
    totals[:lodging] += stays if stays.positive?

    CostLine.categories.keys.filter_map do |key|
      slice(CATEGORY_LABELS[key.to_sym], totals[key.to_sym], CATEGORY_COLORS[key.to_sym])
    end
  end

  # Breakdown slices for the donut, adding a "Remaining" wedge when under budget.
  # Returns { slices:, total: } where total is the reference the wedges sum to.
  def finance_donut(vacation)
    slices = finance_slices(vacation)
    total = vacation.cost

    if vacation.budget_set? && vacation.budget.to_f.positive? && !vacation.over_budget?
      remaining = vacation.budget - total
      slices << { label: "Remaining", amount: remaining, color: REMAINING_COLOR } if remaining.positive?
      total = vacation.budget
    end

    { slices: slices, total: total }
  end

  def finance_donut_style(donut)
    total = donut[:total].to_f
    return "background: #{REMAINING_COLOR};" if total <= 0

    acc = 0.0
    stops = donut[:slices].map do |s|
      pct = (s[:amount].to_f / total) * 100
      start = acc
      acc += pct
      "#{s[:color]} #{start.round(2)}% #{acc.round(2)}%"
    end
    "background: conic-gradient(#{stops.join(', ')});"
  end

  private

  def slice(label, amount, color)
    return nil unless amount.to_f.positive?

    { label: label, amount: amount, color: color }
  end
end
