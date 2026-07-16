import { Controller } from "@hotwired/stimulus"

// Opens/closes a native <dialog> as a modal. Put the controller on a wrapper
// that contains both the trigger (data-action="dialog#open") and the
// <dialog data-dialog-target="dialog">.
export default class extends Controller {
  static targets = ["dialog"]

  open() {
    this.dialogTarget.showModal()
  }

  close() {
    this.dialogTarget.close()
  }

  // Clicking the ::backdrop registers on the dialog element itself.
  clickOutside(event) {
    if (event.target === this.dialogTarget) this.dialogTarget.close()
  }
}
