module FinancesHelper
  EVENT_COLOR = "#f59e0b".freeze
  STAY_COLOR = "#10b981".freeze
  EXPENSE_COLORS = %w[#6366f1 #ec4899 #0ea5e9 #8b5cf6 #f43f5e #14b8a6 #eab308].freeze
  REMAINING_COLOR = "rgba(130,130,130,0.28)".freeze

  # The spend breakdown as {label, amount, color}, largest logical groups first.
  def finance_slices(vacation)
    slices = []
    slices << slice("Events", vacation.events_total, EVENT_COLOR)
    slices << slice("Stays", vacation.stays_total, STAY_COLOR)
    vacation.expenses.each_with_index do |expense, i|
      slices << slice(expense.name, expense.amount, EXPENSE_COLORS[i % EXPENSE_COLORS.size])
    end
    slices.compact
  end

  # Breakdown slices for the donut, adding a "Remaining" wedge when under budget.
  # Returns { slices:, total: } where total is the reference the wedges sum to.
  def finance_donut(vacation)
    slices = finance_slices(vacation)
    total = vacation.planned_total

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
