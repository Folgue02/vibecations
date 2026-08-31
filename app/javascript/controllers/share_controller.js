import { Controller } from "@hotwired/stimulus"

// Sharing a friend code. Copy is the primary act — what people do with a code is
// paste it into a message — and the OS share sheet is offered beside it only
// where there is one, rather than being guessed at behind a single word.
export default class extends Controller {
  static targets = [ "share" ]
  static values = { text: String }

  connect() {
    // Revealed rather than rendered: on a desktop there is no share sheet, and a
    // button that opens nothing is worse than no button.
    if (this.hasShareTarget) this.shareTarget.hidden = !navigator.share
  }

  async copy() {
    try {
      await navigator.clipboard.writeText(this.textValue)
      this.flash("Copied")
    } catch {
      this.flash("Press and hold to copy")
    }
  }

  async share() {
    try {
      await navigator.share({ text: `My Vibecations friend code is ${this.textValue}` })
    } catch {
      // A dismissed share sheet is not a failure and must not say anything.
    }
  }

  flash(word) {
    const button = this.element.querySelector("button")
    const original = button.textContent
    button.textContent = word
    setTimeout(() => { button.textContent = original }, 1200)
  }
}
