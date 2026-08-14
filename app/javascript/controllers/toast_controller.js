import { Controller } from "@hotwired/stimulus"

// A flash toast: slides down + fades in on connect, auto-dismisses after a few
// seconds (or on the close button / click), then fades out and removes itself.
export default class extends Controller {
  connect() {
    requestAnimationFrame(() => this.element.classList.add("toast-in"))
    this.timeout = setTimeout(() => this.dismiss(), 4500)
  }

  disconnect() {
    clearTimeout(this.timeout)
  }

  dismiss() {
    clearTimeout(this.timeout)
    if (this.dismissing) return
    this.dismissing = true
    this.element.classList.remove("toast-in")
    this.element.classList.add("toast-out")
    this.element.addEventListener("transitionend", () => this.element.remove(), { once: true })
    // Fallback in case the transition doesn't fire (e.g. reduced motion).
    setTimeout(() => this.element.remove(), 400)
  }
}
