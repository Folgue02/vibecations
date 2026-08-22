import { Controller } from "@hotwired/stimulus"

// One leg of the travel form. Two independent decisions drive what's on screen:
//
//  - Travelling or not. A leg with no journey puts the date/time/place inputs
//    away entirely rather than leaving them on screen inviting a value the
//    server will discard, and offers a note instead.
//  - How you travel. The number field is relabelled by the chosen mode, so the
//    form never asks a driver for a flight number — a car has no number, so the
//    field is not offered at all. With no mode chosen yet there's nothing to
//    label, so it stays away: the app never guesses that somebody flew.
export default class extends Controller {
  static targets = ["state", "journey", "none", "mode", "numberField", "numberInput", "numberHint"]

  connect() {
    this.refresh()
  }

  refresh() {
    const travelling = this.stateTargets.find((r) => r.checked)?.value !== "not_travelling"
    this.#put(this.journeyTarget, travelling)
    this.#put(this.noneTarget, !travelling)

    const mode = this.modeTargets.find((r) => r.checked)
    const field = mode?.dataset.field
    this.numberFieldTarget.hidden = !field
    if (!field) return

    // The label lives in the float-field's <label>, which the helper renders as
    // the first child of the wrapper.
    const label = this.numberFieldTarget.querySelector("label")
    if (label) label.textContent = `${field} (optional)`
    this.numberInputTarget.placeholder = mode.dataset.example || ""
    this.numberHintTarget.textContent = mode.dataset.hint || ""
  }

  // Hidden inputs are still submitted, so a date typed before the switch was
  // flipped would arrive alongside "not travelling" and the server would have to
  // guess which one the person meant. Disabling keeps the payload matching what
  // is actually on screen. (The model resolves it correctly either way — this is
  // so the two never disagree in the first place.)
  #put(section, shown) {
    section.hidden = !shown
    section.querySelectorAll("input, select, textarea").forEach((el) => { el.disabled = !shown })
  }
}
