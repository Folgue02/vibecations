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
// The *date* is clamped to the chosen place's range (or the trip's when the
// activity isn't in a place) and re-clamped live as the place changes. Since a
// place can carry hours, the *start time* is clamped to them as well — but only
// when the place begins and ends on the same day, because across days its hours
// bound the first and last day rather than every one, and a single min/max cannot
// say that. The end is never bounded: an activity may run past its place.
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

  // The active window: the chosen place's, else the whole trip's. The place
  // selector keeps its chosen row's bounds on the hidden input it writes to (see
  // place_select_controller), so this reads one element and doesn't care how the
  // choice was made.
  bounds() {
    if (this.hasParentTarget && this.parentTarget.value && this.parentTarget.dataset.start) {
      const { start, end, startTime, endTime } = this.parentTarget.dataset
      return { start: start, end: end || "", startTime: startTime || "", endTime: endTime || "" }
    }
    return { start: this.vacationStartValue, end: this.vacationEndValue }
  }

  applyBounds() {
    const { start, end, startTime, endTime } = this.bounds()
    const input = this.startDateTarget
    if (start) input.min = start
    else input.removeAttribute("min")
    if (end) input.max = end
    else input.removeAttribute("max")

    // Only the *start* answers to the place's hours. An activity that runs past
    // the end of its place is ordinary — dinner outlasts the afternoon in town —
    // so the end time is left alone.
    setBound(this.startTimeTarget, "min", startTime)
    setBound(this.startTimeTarget, "max", endTime)
  }
}

// A bound that no longer applies has to be *removed*, not blanked: a stale one
// left on the element silently refuses every value (see UI_PATTERNS).
function setBound(field, name, value) {
  if (value) field.setAttribute(name, value)
  else field.removeAttribute(name)
}
