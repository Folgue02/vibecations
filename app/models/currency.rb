# The set of currencies a trip can be priced in, and how to render an amount in
# one. Symbol-prefixed with Rails' default grouping (e.g. "€1,000.00"); JPY has
# no minor unit. A single source used by both views (see the `money` helper) and
# services (VacationWarnings).
module Currency
  SUPPORTED = {
    "EUR" => { symbol: "€", precision: 2, label: "Euro (€)" },
    "USD" => { symbol: "$", precision: 2, label: "US dollar ($)" },
    "GBP" => { symbol: "£", precision: 2, label: "British pound (£)" },
    "CHF" => { symbol: "CHF ", precision: 2, label: "Swiss franc (CHF)" },
    "JPY" => { symbol: "¥", precision: 0, label: "Japanese yen (¥)" },
    "CAD" => { symbol: "C$", precision: 2, label: "Canadian dollar (C$)" },
    "AUD" => { symbol: "A$", precision: 2, label: "Australian dollar (A$)" }
  }.freeze

  DEFAULT = "EUR".freeze

  def self.spec(code)
    SUPPORTED.fetch(code, SUPPORTED[DEFAULT])
  end

  def self.symbol(code)
    spec(code)[:symbol]
  end

  def self.format(amount, code)
    s = spec(code)
    ActiveSupport::NumberHelper.number_to_currency(amount, unit: s[:symbol], precision: s[:precision])
  end

  # [label, code] pairs for a select, in declaration order.
  def self.options
    SUPPORTED.map { |code, s| [ s[:label], code ] }
  end
end
