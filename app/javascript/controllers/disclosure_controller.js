import { Controller } from "@hotwired/stimulus"

// A simple expand/collapse for a collapsible section (a place card, or a day
// dropdown in the timeline): the toggle shows/hides the body and rotates the
// chevron. Starts expanded. expand()/collapse() are public so a group controller
// can drive many at once (see disclosure-group).
export default class extends Controller {
  static targets = ["body", "chevron"]

  toggle() {
    this.bodyTarget.hidden ? this.expand() : this.collapse()
  }

  expand() {
    this.#set(true)
  }

  collapse() {
    this.#set(false)
  }

  // Chevron points down when expanded (rotate-90), right when collapsed.
  #set(open) {
    this.bodyTarget.hidden = !open
    if (this.hasChevronTarget) this.chevronTarget.classList.toggle("rotate-90", open)
    this.element.setAttribute("aria-expanded", String(open))
  }
}
