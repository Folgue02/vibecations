import { Controller } from "@hotwired/stimulus"

// A Turbo-loaded <dialog> modal (desktop) / bottom-sheet (mobile). Auto-opens on
// connect, animates in via .modal-in, and on close animates out then clears its
// #modal turbo-frame so the same form can be reopened later. Close via the ✕
// button (modal#close), Esc / backdrop (the native cancel/close + clickOutside).
export default class extends Controller {
  connect() {
    if (!this.element.open) this.element.showModal()
    requestAnimationFrame(() => this.element.classList.add("modal-in"))
    this.element.addEventListener("cancel", this.onCancel)
  }

  disconnect() {
    this.element.removeEventListener("cancel", this.onCancel)
  }

  // Esc key: animate out instead of the instant native close.
  onCancel = (event) => {
    event.preventDefault()
    this.close()
  }

  close(event) {
    event?.preventDefault()
    if (this.closing) return
    this.closing = true
    this.element.classList.remove("modal-in")
    const finish = () => {
      this.element.close()
      const frame = this.element.closest("turbo-frame")
      if (frame) frame.innerHTML = ""
      else this.element.remove()
    }
    this.element.addEventListener("transitionend", finish, { once: true })
    setTimeout(finish, 400) // fallback if no transition fires
  }

  // Click on the ::backdrop registers on the dialog element itself.
  clickOutside(event) {
    if (event.target === this.element) this.close(event)
  }
}
