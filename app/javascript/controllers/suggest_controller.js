import { Controller } from "@hotwired/stimulus"

// Clicking a suggestion chip fills the "input" target with its data-value and
// moves focus to the "focus" target (e.g. the amount field).
export default class extends Controller {
  static targets = ["input", "focus"]

  pick(event) {
    event.preventDefault()
    this.inputTarget.value = event.currentTarget.dataset.value
    if (this.hasFocusTarget) this.focusTarget.focus()
  }
}
