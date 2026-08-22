import { Controller } from "@hotwired/stimulus"

// Drives every day dropdown in a timeline at once ("Collapse all" / "Expand
// all"). It targets only the day-level disclosures (marked data-timeline-day)
// within its own subtree, so it leaves place-card disclosures — and any other
// timeline on the page — untouched.
export default class extends Controller {
  // Instant, not animated: a single day sliding open is feedback for the tap
  // that caused it; eight sliding at once is just noise, and half a second of
  // everything moving before the page settles.
  expandAll() {
    this.#days().forEach((d) => d.expand({ animate: false }))
  }

  collapseAll() {
    this.#days().forEach((d) => d.collapse({ animate: false }))
  }

  #days() {
    return Array.from(this.element.querySelectorAll("[data-timeline-day]"))
      .map((el) => this.application.getControllerForElementAndIdentifier(el, "disclosure"))
      .filter(Boolean)
  }
}
