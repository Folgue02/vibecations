import { Controller } from "@hotwired/stimulus"

// A deep-linked overlay renders the TRIP PAGE at the item's own URL
// (/events/5/edit), so the address bar disagrees with what is on screen. Left
// alone, Turbo's post-save page refresh re-fetches that URL and the overlay
// springs back open. Rewriting the entry to the trip page keeps the address bar
// honest and makes a refresh, a reload and a back-navigation all land on the
// trip page with the overlay closed.
//
// replaceState (not pushState): the deep link is where we already are, not a new
// step, and history.state is carried over so Turbo's own history index survives.
export default class extends Controller {
  static values = { path: String }

  connect() {
    if (!this.pathValue) return
    const here = window.location.pathname + window.location.search
    if (here === this.pathValue) return

    window.history.replaceState(window.history.state, "", this.pathValue)
  }
}
