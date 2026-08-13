import { Controller } from "@hotwired/stimulus"

// Add/remove itemised cost lines on the event form. "Add" clones a hidden
// <template> row, giving it a unique index so Rails treats it as a new record.
// Removing a saved row flags its _destroy input (so Rails deletes it on save);
// removing a brand-new row just drops it from the DOM.
export default class extends Controller {
  static targets = ["rows", "template"]

  add(event) {
    event.preventDefault()
    const html = this.templateTarget.innerHTML.replace(/NEW_RECORD/g, new Date().getTime())
    this.rowsTarget.insertAdjacentHTML("beforeend", html)
  }

  remove(event) {
    event.preventDefault()
    const row = event.target.closest("[data-cost-lines-target='row']")
    const persisted = row.querySelector("input[name*='[id]']")
    if (persisted) {
      row.querySelector("input[name*='[_destroy]']").value = "1"
      row.hidden = true
    } else {
      row.remove()
    }
  }
}
