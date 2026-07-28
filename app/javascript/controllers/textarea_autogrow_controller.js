import { Controller } from "@hotwired/stimulus"

// A chat composer textarea: grows with its content, and submits on Enter
// (Shift+Enter inserts a newline).
export default class extends Controller {
  connect() {
    this.grow()
  }

  grow() {
    this.element.style.height = "auto"
    this.element.style.height = `${this.element.scrollHeight}px`
  }

  submit(event) {
    if (event.shiftKey) return
    event.preventDefault()
    this.element.form.requestSubmit()
  }
}
