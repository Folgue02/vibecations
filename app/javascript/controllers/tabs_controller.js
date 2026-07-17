import { Controller } from "@hotwired/stimulus"

// Simple client-side tabs. Tab buttons carry data-tab-name and
// data-action="tabs#select"; panels carry data-tabs-target="panel" +
// data-tab-name. The active tab is reflected in the URL hash for deep-linking.
export default class extends Controller {
  static targets = ["tab", "panel"]

  connect() {
    const hash = window.location.hash.replace("#", "")
    const initial = this.panelNames().includes(hash) ? hash : this.panelNames()[0]
    this.show(initial)
  }

  select(event) {
    const name = event.currentTarget.dataset.tabName
    this.show(name)
    history.replaceState(null, "", `#${name}`)
  }

  show(name) {
    this.panelTargets.forEach((p) => { p.hidden = p.dataset.tabName !== name })
    this.tabTargets.forEach((t) => t.classList.toggle("tab-active", t.dataset.tabName === name))
  }

  panelNames() {
    return this.panelTargets.map((p) => p.dataset.tabName)
  }
}
