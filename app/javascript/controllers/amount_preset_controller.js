import { Controller } from "@hotwired/stimulus"

// Preset chips in the finance overlay fill the amount field in one tap. Each
// chip carries its own value, computed server-side (FinancesHelper#finance_presets),
// so the controller only writes it — no arithmetic lives in the browser.
export default class extends Controller {
  static targets = ["input"]

  apply(event) {
    this.inputTarget.value = event.params.value
    this.inputTarget.dispatchEvent(new Event("input", { bubbles: true }))
    this.inputTarget.focus()
  }
}
