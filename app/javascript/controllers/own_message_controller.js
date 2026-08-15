import { Controller } from "@hotwired/stimulus"

// Marks a chat message as the reader's own. Messages are rendered once and
// broadcast to every participant, so the server can't decide this — and the
// broadcast renders outside a request, where there's no current_user at all.
// The page carries the reader's id in a meta tag; we compare and add .is-own,
// which flips the row to the right and colours the bubble (see application.css).
export default class extends Controller {
  static values = { userId: Number }

  connect() {
    const me = document.querySelector('meta[name="current-user-id"]')?.content
    if (me && Number(me) === this.userIdValue) this.element.classList.add("is-own")
  }
}
