import { Controller } from "@hotwired/stimulus"

// Share a friend code: the OS share sheet where there is one (every phone), the
// clipboard everywhere else. A code is read out loud or pasted into a message —
// both are share, not copy, on the device most people use this on.
export default class extends Controller {
  static values = { text: String }

  async share() {
    const text = `My Vibecations friend code is ${this.textValue}`
    try {
      // The clipboard first: "Copy" is what the button says, and pasting into a
      // message is what people do with a code. The share sheet is offered only
      // where the clipboard isn't available (older Safari over plain http).
      if (navigator.clipboard) {
        await navigator.clipboard.writeText(this.textValue)
        this.flash("Copied")
      } else if (navigator.share) {
        await navigator.share({ text })
      }
    } catch {
      // A dismissed share sheet is not a failure and must not say anything.
    }
  }

  flash(word) {
    const original = this.element.textContent
    this.element.textContent = word
    setTimeout(() => { this.element.textContent = original }, 1200)
  }
}
