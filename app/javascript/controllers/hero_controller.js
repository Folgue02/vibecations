import { Controller } from "@hotwired/stimulus"

// Disco-Elysium-style hero. On mobile, tapping the trip title toggles
// data-hero-open on the banner: the description unfurls inside the banner (see
// .hero-reveal in application.css) and the member avatars tuck away. On desktop
// the description is shown permanently via CSS, so the toggle is inert there
// (the title button is lg:pointer-events-none anyway).
export default class extends Controller {
  toggle(event) {
    const open = this.element.dataset.heroOpen !== "true"
    this.element.dataset.heroOpen = open ? "true" : "false"
    event.currentTarget.setAttribute("aria-expanded", open)
  }
}
