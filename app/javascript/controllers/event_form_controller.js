import { Controller } from "@hotwired/stimulus"

// Toggles the activity form's scheduling inputs:
//  - "All day" switches the start (and end) between date and datetime inputs,
//    and the duration unit between days and hours.
//  - The end mode ("none" / "duration" / "end") reveals the matching inputs.
//  - Clamps the date/time pickers to the selected place's range (or the trip's
//    range when the activity isn't in a place), updating live as the place changes.
// (Places use a plain date range, so they don't attach this controller.)
export default class extends Controller {
  static targets = [
    "allDay", "timedStart", "dateStart",
    "endMode", "durationField", "unit", "timedEnd", "dateEnd",
    "parent", "startDate", "endDate", "startTime", "endTime"
  ]
  static values = { vacationStart: String, vacationEnd: String }

  connect() {
    this.refresh()
  }

  refresh() {
    const allDay = this.allDayTarget.checked
    const mode = this.endModeTarget.value

    this.timedStartTarget.hidden = allDay
    this.dateStartTarget.hidden = !allDay
    this.unitTarget.textContent = allDay ? "days" : "hours"

    this.durationFieldTarget.hidden = mode !== "duration"
    this.timedEndTarget.hidden = !(mode === "end" && !allDay)
    this.dateEndTarget.hidden = !(mode === "end" && allDay)

    // Which end input is in play just changed, and the ordering constraints are
    // built from it — so the bounds have to be recomputed here, not only when a
    // value changes. Without this, switching to "No end" left the old end still
    // clamping the start from a hidden field.
    this.applyBounds()
  }

  // The active date window: the chosen place's range, else the whole trip.
  bounds() {
    if (this.hasParentTarget && this.parentTarget.value) {
      const option = this.parentTarget.selectedOptions[0]
      if (option && option.dataset.start) {
        return { start: option.dataset.start, end: option.dataset.end || "" }
      }
    }
    return { start: this.vacationStartValue, end: this.vacationEndValue }
  }

  applyBounds() {
    const { start, end } = this.bounds()
    // An end input only constrains the start while it is the one in play. A
    // hidden leftover must never narrow anything — that is how "No end" used to
    // leave the start unpickable.
    const ending = this.endModeTarget.value === "end"
    const allDay = this.allDayTarget.checked
    // Date pickers take YYYY-MM-DD; datetime pickers span the whole day.
    this.#clampPair(this.startDateTarget, this.endDateTarget, start, end, ending && allDay)
    this.#clampPair(this.startTimeTarget, this.endTimeTarget,
                    start && `${start}T00:00`, end && `${end}T23:59`, ending && !allDay)
  }

  // Bound both inputs to [min, max], and keep them ordered — asymmetrically.
  //
  // The ordering is a convenience *on top of* the bounds and may never contradict
  // them. A value that is itself outside [min, max] is stale (the place moved
  // under it) and is ignored as a constraint. Deriving a bound from one anyway is
  // how a place moved from the 2nd to the 3rd left the start with
  // min=3rd, max=2nd — an empty range, which a date picker expresses as refusing
  // every date you try. See UI_PATTERNS gotchas.
  #clampPair(startEl, endEl, min, max, ordered = true) {
    this.#clamp(startEl, min, max)
    this.#clamp(endEl, min, max)
    if (!startEl || !endEl) return

    // The end follows the start even while hidden: keeping it in step means the
    // right floor is already there the moment the reader switches the end on.
    if (within(startEl.value, min, max)) endEl.min = latest(min, startEl.value)

    // The start, though, is only ever constrained by an end that is in play —
    // and only while that end still belongs to the current window.
    if (ordered && within(endEl.value, min, max)) {
      const startMax = earliest(max, endEl.value)
      if (startMax) startEl.max = startMax
    }
  }

  #clamp(input, min, max) {
    if (!input) return
    if (min) input.min = min
    else input.removeAttribute("min")
    if (max) input.max = max
    else input.removeAttribute("max")
  }
}

// ISO date/datetime strings sort lexicographically the same as chronologically.

// Is this value usable as a constraint on the other input? An empty one says
// nothing, and one outside the window is left over from before the window moved.
function within(value, min, max) {
  if (!value) return false
  if (min && value < min) return false
  if (max && value > max) return false
  return true
}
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
