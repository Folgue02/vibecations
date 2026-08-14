import { Controller } from "@hotwired/stimulus"

// Toggles between named views within a container (e.g. the Events panel's
// List and Map). Buttons carry data-view-name + data-action="view-switch#select";
// views carry data-view-switch-target="view" + data-view-name. Revealing a view
// that holds a Leaflet map is fine — the map controller re-fits via its own
// ResizeObserver once it has a real size.
export default class extends Controller {
  static targets = ["view", "btn"]

  select(event) {
    const name = event.currentTarget.dataset.viewName
    this.viewTargets.forEach((v) => { v.hidden = v.dataset.viewName !== name })
    this.btnTargets.forEach((b) => b.classList.toggle("active", b.dataset.viewName === name))
  }
}
