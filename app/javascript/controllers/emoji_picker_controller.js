import { Controller } from "@hotwired/stimulus"

// A palette of emoji buttons that set a hidden input. Clicking a chosen emoji
// again clears it. Highlights the current selection (incl. on load, for edit).
export default class extends Controller {
  static targets = ["input", "option"]

  connect() {
    this.highlight(this.inputTarget.value)
  }

  select(event) {
    const value = event.currentTarget.dataset.emoji
    const next = this.inputTarget.value === value ? "" : value
    this.inputTarget.value = next
    this.highlight(next)
  }

  highlight(value) {
    this.optionTargets.forEach((o) => {
      o.classList.toggle("emoji-active", o.dataset.emoji === value && value !== "")
    })
  }
}
