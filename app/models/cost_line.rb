# A typed, itemised money line on the plan. It hangs off an Event (an activity or
# a place) or the Vacation itself (general costs not tied to any one item) — never
# a Stay, which is inherently lodging and carries its own price. Only lines on
# *confirmed* events count toward the trip's Cost; vacation-level lines always do
# (see Vacation#counted_cost_lines).
class CostLine < ApplicationRecord
  belongs_to :costable, polymorphic: true

  # Builtin expense categories. Declaration order is the display order in the
  # spend breakdown.
  enum :category, {
    transport: 0, food: 1, drinks: 2, lodging: 3, tickets: 4, shopping: 5, misc: 6
  }

  validates :amount, numericality: { greater_than_or_equal_to: 0 }
  validates :label, length: { maximum: 100 }, allow_blank: true
end
