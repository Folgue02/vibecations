import { Controller } from "@hotwired/stimulus"

// The activity form's scheduling inputs: a day, a time if it has one, and an end
// time if it has one of those.
//
// **The time decides whether this is an all-day thing** — there is no "All day"
// switch, because a switch can contradict the fields beside it, and that
// contradiction is what once left the date pickers refusing every date (see
// UI_PATTERNS). No time means one whole day, which has no end worth stating, so
// the end field goes with it.
//
// Only the *date* is clamped to the chosen place's range (or the trip's when the
// activity isn't in a place) and re-clamped live as the place changes. A time of
// day is never out of range, and an end that rolls past midnight is checked on
// the server against the place it belongs to — the one place that can say.
export default class extends Controller {
  static targets = [ "startDate", "startTime", "endsRow", "endTime", "parent" ]
  static values = { vacationStart: String, vacationEnd: String }

  connect() {
    this.refresh()
  }

  refresh() {
    this.endsRowTarget.hidden = this.startTimeTarget.value === ""
    // An end left behind by a time that has just been cleared would be saved
    // against an all-day event, which cannot have one.
    if (this.endsRowTarget.hidden) this.endTimeTarget.value = ""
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
    const input = this.startDateTarget
    if (start) input.min = start
    else input.removeAttribute("min")
    if (end) input.max = end
    else input.removeAttribute("max")
  }
}
