import { Controller } from "@hotwired/stimulus"

// Copying a friend code. Copy is the whole act — what people do with a code is
// paste it into a message — and the app has nowhere else to share it to.
export default class extends Controller {
  static values = { text: String }

  async copy() {
    try {
      await navigator.clipboard.writeText(this.textValue)
      this.flash("Copied")
    } catch {
      this.flash("Press and hold to copy")
    }
  }

  flash(word) {
    const original = this.element.textContent
    this.element.textContent = word
    setTimeout(() => { this.element.textContent = original }, 1200)
  }
}
