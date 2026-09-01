# A typed, itemised money line on the plan. It hangs off an Event (an activity or
# a place) or the Vacation itself (general costs not tied to any one item) — never
# a Stay, which is inherently lodging and carries its own price. Only lines on
# *confirmed* events count toward the trip's Cost; vacation-level lines always do
# (see Vacation#counted_cost_lines).
class CostLine < ApplicationRecord
  include BroadcastsTripRefresh
  belongs_to :costable, polymorphic: true
  # Who entered it. Only general (vacation-level) lines carry this: a line on an
  # event belongs to the event, which already records its own author. Optional,
  # so lines that predate the column stay valid.
  belongs_to :created_by, class_name: "User", optional: true

  # Builtin expense categories. Declaration order is the display order in the
  # spend breakdown.
  enum :category, {
    transport: 0, food: 1, drinks: 2, lodging: 3, tickets: 4, shopping: 5, misc: 6
  }

  validates :amount, numericality: { greater_than_or_equal_to: 0 }
  validates :label, length: { maximum: 100 }, allow_blank: true

  # General costs are the trip's own lines — the ones with nothing on the
  # itinerary to hang off.
  def general?
    costable_type == "Vacation"
  end

  private

  # A cost belongs to an event, a stay or the trip itself — whichever it hangs
  # off knows the trip.
  def broadcast_trip
    costable.is_a?(Vacation) ? costable : costable&.vacation
  end
end
