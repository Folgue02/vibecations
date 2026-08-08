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
    this.applyBounds()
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
    // Date pickers take YYYY-MM-DD; datetime pickers span the whole day.
    this.#clampPair(this.startDateTarget, this.endDateTarget, start, end)
    this.#clampPair(this.startTimeTarget, this.endTimeTarget, start && `${start}T00:00`, end && `${end}T23:59`)
  }

  // Bound both inputs to [min, max], and additionally keep them ordered: the end
  // can't be set before the start, nor the start after the end.
  #clampPair(startEl, endEl, min, max) {
    this.#clamp(startEl, min, max)
    this.#clamp(endEl, min, max)
    if (!startEl || !endEl) return
    endEl.min = latest(min, startEl.value)
    const startMax = earliest(max, endEl.value)
    if (startMax) startEl.max = startMax
    else startEl.removeAttribute("max")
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
