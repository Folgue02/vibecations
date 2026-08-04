import { Controller } from "@hotwired/stimulus"

// Attached to a hidden theme field on the sign-up form. On connect it reads the
// visitor's OS colour-scheme so a new account defaults to the dark theme when
// the browser prefers dark. The field's server-rendered value ("light") stands
// when JS is unavailable, and the submitted value is validated against
// User::THEMES on the server.
export default class extends Controller {
  connect() {
    if (window.matchMedia?.("(prefers-color-scheme: dark)").matches) {
      this.element.value = "dark"
    }
  }
}
