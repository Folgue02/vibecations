import { Controller } from "@hotwired/stimulus"

// Keeps a start/end date pair consistent in the pickers: the end can't be set
// before the start, and the start can't be set after the end. Each input's own
// server-rendered min/max (e.g. the trip's range) is respected as the outer
// bound — this only tightens it based on the sibling's current value.
export default class extends Controller {
  static targets = ["start", "end"]

  connect() {
    // Capture the outer bounds once, so re-syncing never widens past them.
    this.baseEndMin = this.hasEndTarget ? this.endTarget.min : ""
    this.baseStartMax = this.hasStartTarget ? this.startTarget.max : ""
    this.sync()
  }

  sync() {
    if (!this.hasStartTarget || !this.hasEndTarget) return
    this.endTarget.min = latest(this.baseEndMin, this.startTarget.value)
    this.startTarget.max = earliest(this.baseStartMax, this.endTarget.value)
  }
}

// ISO date/datetime strings sort lexicographically the same as chronologically.
function latest(a, b) {
  if (!a) return b || ""
  if (!b) return a
  return a > b ? a : b
}

function earliest(a, b) {
  if (!a) return b || ""
  if (!b) return a
  return a < b ? a : b
}
