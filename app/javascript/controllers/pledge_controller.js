import { Controller } from "@hotwired/stimulus"

// The pledge input lets you enter a dollar amount or a percent of the budget.
// The visible entry + mode drive a hidden field that always submits dollars, so
// a percentage is converted against the cap at entry time (not stored live).
export default class extends Controller {
  static targets = ["entry", "mode", "amount", "hint"]
  static values = { cap: Number, symbol: { type: String, default: "$" } }

  connect() {
    this.recompute()
  }

  recompute() {
    const raw = parseFloat(this.entryTarget.value) || 0
    const asPercent = this.hasModeTarget && this.modeTarget.value === "percent"

    if (asPercent && this.hasCapValue && this.capValue > 0) {
      const dollars = (raw / 100) * this.capValue
      this.amountTarget.value = dollars.toFixed(2)
      this.hintTarget.textContent = `= ${this.symbolValue}${dollars.toFixed(2)}`
    } else {
      this.amountTarget.value = raw
      this.hintTarget.textContent = ""
    }
  }
}
