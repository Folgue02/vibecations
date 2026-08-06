import { Controller } from "@hotwired/stimulus"

// A simple expand/collapse for a place card: the toggle shows/hides the body
// (its activities) and rotates the chevron. Starts expanded.
export default class extends Controller {
  static targets = ["body", "chevron"]

  toggle() {
    const collapsed = (this.bodyTarget.hidden = !this.bodyTarget.hidden)
    // Chevron points down when expanded (rotate-90), right when collapsed.
    if (this.hasChevronTarget) this.chevronTarget.classList.toggle("rotate-90", !collapsed)
    this.element.setAttribute("aria-expanded", String(!collapsed))
  }
}
