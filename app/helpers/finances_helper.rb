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

  # The dot beside a cost line, in the same hue the donut gives that category —
  # so a colour means one thing across the panel. Part of the data-visualisation
  # palette, not theme chrome (see CATEGORY_COLORS).
  def cost_category_color(category)
    CATEGORY_COLORS[category.to_sym] || CATEGORY_COLORS[:misc]
  end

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
      slices << { label: "Remaining", amount: remaining, color: REMAINING_COLOR, remaining: true } if remaining.positive?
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


  # ---- The finances panel ------------------------------------------------

  # A money amount stated as a display figure: major units big, minor units
  # (the cents) smaller and muted. `variant: :sm` is the supporting size.
  # Currencies with no minor unit (JPY) simply render one span — the split is
  # keyed off the currency's precision, never off the string's shape: "¥154,300"
  # has a separator in the same position a decimal point would sit.
  def money_figure(amount, variant: :lg, vacation: @vacation)
    major, minor = money_parts(amount, vacation)
    classes = [ "money-figure", ("money-figure-sm" if variant == :sm) ].compact.join(" ")

    content_tag :span, class: classes do
      safe_join([ content_tag(:span, major),
                  (content_tag(:span, minor, class: "money-figure-minor") if minor) ].compact)
    end
  end

  # How far along a bar is, capped at 100 — the width for a .meter-fill. For
  # prose ("x% of the target") use +finance_pct+, which doesn't clamp.
  def finance_meter_pct(value, target)
    [ finance_pct(value, target), 100.0 ].min
  end

  # The smallest amount this trip's currency can express: 0.01 normally, 1 for a
  # currency with no minor unit. Used as the amount input's step.
  def amount_step(vacation)
    digits = currency_precision(vacation)
    digits.positive? ? (10**-digits).to_f : 1
  end

  # The plain, uncapped percentage — 180% of the target is a true sentence.
  def finance_pct(value, target)
    return 0 if target.nil? || target.to_f <= 0

    (value.to_f / target.to_f * 100).round(1)
  end

  # The overlay spec (see shared/_modal_slot) for the budget target.
  def budget_form_modal(vacation)
    {
      tab: "finances", title: "Budget target",
      partial: "finances/amount_form",
      locals: { vacation: vacation, kind: :budget, pledge: nil },
      footer: { partial: "finances/amount_form_actions",
                locals: { vacation: vacation, kind: :budget, pledge: nil } }
    }
  end

  # The overlay spec for one general cost line.
  def general_cost_form_modal(vacation, line)
    {
      tab: "finances", title: line.persisted? ? "Edit cost" : "Add a cost",
      partial: "general_costs/form",
      locals: { vacation: vacation, line: line },
      footer: { partial: "general_costs/form_actions",
                locals: { vacation: vacation, line: line } }
    }
  end

  # The overlay spec for your own pledge (add and change are the same upsert).
  def pledge_form_modal(vacation, pledge)
    {
      tab: "finances", title: pledge.persisted? ? "Your pledge" : "Make a pledge",
      partial: "finances/amount_form",
      locals: { vacation: vacation, kind: :pledge, pledge: pledge },
      footer: { partial: "finances/amount_form_actions",
                locals: { vacation: vacation, kind: :pledge, pledge: pledge } }
    }
  end

  # One-tap values for the overlay's amount field, as [{label:, value:}].
  # Everything is computed from real numbers, and anything that doesn't apply
  # (no budget, nothing short, no itinerary yet) is simply dropped.
  def finance_presets(vacation, kind, pledge = nil)
    kind.to_sym == :budget ? budget_presets(vacation) : pledge_presets(vacation, pledge)
  end

  # Rounded up to two significant figures, so a preset above the plan cost reads
  # as a decision ("€1,100") rather than an arithmetic result ("€1,130.80").
  def finance_round_up(value)
    amount = value.to_f.ceil
    return 0 if amount <= 0

    step = amount >= 100 ? 10**(amount.to_s.length - 2) : 10
    (amount / step.to_f).ceil * step
  end

  private

  # ["€1,234", ".56"] — the major units and, only for a currency that has one,
  # the minor unit tail (separator included). Precision decides, not the text:
  # a zero-precision currency's grouping separator is not a decimal point.
  def money_parts(amount, vacation)
    text = money(amount, vacation)
    digits = currency_precision(vacation)
    return [ text, nil ] if text.blank? || !digits.positive?

    text.split(/(?=[.,]\d{#{digits}}\z)/, 2)
  end

  def currency_precision(vacation)
    Currency.spec(vacation&.currency || Currency::DEFAULT)[:precision].to_i
  end

  def budget_presets(vacation)
    cost = vacation.cost
    return [] unless cost.positive?

    presets = [ { label: "Plan cost", value: cost } ]
    presets << { label: "Round up", value: finance_round_up(cost * 1.1) }
    presets << { label: "With headroom", value: finance_round_up(cost * 1.25) }
    dedupe_presets(presets, vacation, vacation.budget)
  end

  # The gap chips ("Cover the rest", "Match the target") only exist to close a
  # shortfall — on a fully funded trip they'd ask you to put in more for nothing.
  def pledge_presets(vacation, pledge)
    mine = pledge&.amount || 0
    presets = []
    presets << { label: "Fair share", value: vacation.per_person_share } if vacation.cost.positive?

    if vacation.budget_set? && vacation.budget.positive?
      short = vacation.budget - vacation.funds
      if short.positive?
        presets << { label: "Cover the rest", value: mine + short }
        presets << { label: "Match the target", value: vacation.budget }
      end
    end

    dedupe_presets(presets, vacation, mine)
  end

  # Same amount twice is one chip; a zero chip is no chip; and a chip that would
  # set the field to what it already holds does nothing, so it isn't offered.
  def dedupe_presets(presets, vacation, current = nil)
    now = current.to_f.round(2)
    presets.select { |p| p[:value].to_f.positive? }
           .uniq { |p| p[:value].to_f.round(2) }
           .reject { |p| p[:value].to_f.round(2) == now }
           .map { |p| p.merge(display: money(p[:value], vacation)) }
  end

  def slice(label, amount, color)
    return nil unless amount.to_f.positive?

    { label: label, amount: amount, color: color }
  end
end
