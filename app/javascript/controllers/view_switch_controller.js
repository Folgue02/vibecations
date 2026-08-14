import { Controller } from "@hotwired/stimulus"

// Toggles between named views within a container (e.g. the Events panel's List
// and Map). Buttons carry data-view-name + data-action="view-switch#select";
// views carry data-view-switch-target="view" + data-view-name. "listonly" /
// "maponly" targets are chrome that belongs to just one view (the itinerary
// controls vs. the map legend). Revealing a Leaflet map is fine — the map
// controller re-fits via its own ResizeObserver once it has a real size.
export default class extends Controller {
  static targets = ["view", "btn", "listonly", "maponly"]

  connect() {
    this.apply(this.activeName())
  }

  select(event) {
    this.apply(event.currentTarget.dataset.viewName)
  }

  apply(name) {
    this.viewTargets.forEach((v) => { v.hidden = v.dataset.viewName !== name })
    this.btnTargets.forEach((b) => b.classList.toggle("active", b.dataset.viewName === name))
    this.listonlyTargets.forEach((el) => { el.hidden = name !== "list" })
    this.maponlyTargets.forEach((el) => { el.hidden = name !== "map" })
  }

  activeName() {
    const active = this.btnTargets.find((b) => b.classList.contains("active"))
    return active ? active.dataset.viewName : (this.viewTargets[0]?.dataset.viewName || "list")
  }
}
