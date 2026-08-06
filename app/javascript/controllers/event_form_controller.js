import { Controller } from "@hotwired/stimulus"

// Toggles the activity form's scheduling inputs:
//  - "All day" switches the start (and end) between date and datetime inputs,
//    and the duration unit between days and hours.
//  - The end mode ("none" / "duration" / "end") reveals the matching inputs.
// (Places use a plain date range, so they don't attach this controller.)
export default class extends Controller {
  static targets = [
    "allDay", "timedStart", "dateStart",
    "endMode", "durationField", "unit", "timedEnd", "dateEnd"
  ]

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
  }
}
