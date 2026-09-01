import { Controller } from "@hotwired/stimulus"

// Keeps a start/end date pair consistent in the pickers: the end can't be set
// before the start, and the start can't be set after the end. Each input's own
// server-rendered min/max (e.g. the trip's range) is respected as the outer
// bound — this only tightens it based on the sibling's current value.
export default class extends Controller {
  static targets = ["start", "end", "startTime", "endTime"]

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
    this.syncTimes()
  }

  // The pickers can only keep the *dates* in order. When both ends land on the
  // same day the clock decides, and a place never rolls over into tomorrow the
  // way a late activity does — so "18:00 → 09:00" is simply backwards. Say it in
  // the form instead of sending the whole thing to the server to be told.
  //
  // A blank To date means the start's day, which is exactly the case the server
  // used to accept as "the next morning".
  syncTimes() {
    if (!this.hasStartTimeTarget || !this.hasEndTimeTarget) return

    const sameDay = !this.endTarget.value || this.endTarget.value === this.startTarget.value
    const backwards = sameDay && this.startTimeTarget.value && this.endTimeTarget.value &&
      this.endTimeTarget.value < this.startTimeTarget.value

    this.endTimeTarget.setCustomValidity(backwards ? "This place would end before it starts." : "")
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
