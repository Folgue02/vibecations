import { Controller } from "@hotwired/stimulus"

// Simple client-side tabs. Tab buttons carry data-tab-name and
// data-action="tabs#select"; panels carry data-tabs-target="panel" +
// data-tab-name.
//
// The *server* decides which panel is open on load: it renders every other
// panel with the `hidden` attribute (the trip page picks the panel from
// ?tab=…). This controller only handles switching after load, and a `#name`
// deep link, which the server can't see. Switching writes both the query param
// and the fragment, so the URL always says which tab is open and a reload — or
// a Turbo refresh, which re-fetches the current URL — comes back to it.
//
// "tripbar" targets state the trip's identity *because* the hero isn't on
// screen, so they hide themselves on the panel that owns the hero (home).
export default class extends Controller {
  static targets = ["tab", "panel", "tripbar"]

  connect() {
    this.applyHash = this.applyHash.bind(this)
    // Adopt whatever the server rendered as open, unless a fragment overrides
    // it. show() is called either way so the tab highlight and the trip bar
    // agree with the panels.
    const hash = this.hashName()
    const rendered = this.serverPanel() // read before show() rewrites `hidden`
    const shown = this.showRenderable(hash || rendered)
    // Only touch the URL when it doesn't already describe what's on screen.
    if (shown !== rendered) this.writeUrl(shown)
    // Changing only the fragment never reloads the page, so a second visit to
    // #stays has to be watched for.
    window.addEventListener("hashchange", this.applyHash)
    this.onResize = this.onResize.bind(this)
    window.addEventListener("resize", this.onResize)
  }

  disconnect() {
    window.removeEventListener("hashchange", this.applyHash)
    window.removeEventListener("resize", this.onResize)
  }

  select(event) {
    // The trip bar and the sidebar trip block are real links (#home). A plain
    // click is ours; a modified one (new tab, new window, middle click) belongs
    // to the browser.
    if (event.metaKey || event.ctrlKey || event.shiftKey || event.altKey || event.button > 0) return
    event.preventDefault()
    const name = event.currentTarget.dataset.tabName
    // Cross-fade the swap, the same way the theme switcher does. Only here:
    // connect() and hashchange run on load or on a browser navigation, where an
    // animation would be noise rather than feedback.
    this.crossFade(() => this.writeUrl(this.showRenderable(name)))
  }

  // A view transition if the browser has one and the reader wants motion,
  // otherwise the plain swap. The root transition is also used for theme
  // changes, which are deliberately slower — data-tab-switch scopes a quicker
  // duration to this one (see application.css).
  crossFade(apply) {
    const still = window.matchMedia("(prefers-reduced-motion: reduce)").matches
    if (still || !document.startViewTransition) return apply()

    const root = document.documentElement
    root.dataset.tabSwitch = ""
    const transition = document.startViewTransition(apply)
    transition.finished.finally(() => delete root.dataset.tabSwitch)
  }

  // Always reconcile the URL with what ended up on screen: healing silently
  // would leave the address bar naming a panel that isn't open, and the next
  // turbo_stream.refresh would re-fetch *that* one and swap the page under the
  // reader.
  applyHash() {
    const hash = this.hashName()
    if (hash) this.writeUrl(this.showRenderable(hash))
  }

  // A panel can stop being renderable without any navigation — rotate a tablet
  // from portrait to landscape on Members and the column it names goes blank.
  // Re-run the fallback against the new width.
  onResize() {
    const open = this.panelTargets.find((p) => !p.hidden)
    if (open) this.writeUrl(this.showRenderable(open.dataset.tabName))
  }

  show(name) {
    this.panelTargets.forEach((p) => { p.hidden = p.dataset.tabName !== name })
    this.tabTargets.forEach((t) => t.classList.toggle("tab-active", t.dataset.tabName === name))
    this.tripbarTargets.forEach((b) => { b.hidden = name === "home" })
  }

  // ?tab= is what the server reads (a fragment never reaches it); the fragment
  // is kept in step so an in-page anchor still describes the open tab.
  writeUrl(name) {
    const url = new URL(window.location)
    url.searchParams.set("tab", name)
    url.hash = name
    // Through Turbo, not `history.replaceState`. Turbo Drive owns history: a raw
    // replaceState moves the address bar without telling it, so its idea of the
    // current location goes stale and the next Back restores the *URL* without
    // rendering the page you asked for — you sit on the profile with the trip's
    // URL, and a second Back overshoots to the trips list.
    window.Turbo.navigator.history.replace(url)
  }

  // The one thing the server can't answer: whether the chosen panel exists at
  // *this width*. The Members panel is `lg:hidden` (desktop shows the rail
  // instead), so a URL naming it on a wide screen would leave the column blank.
  // Falls back to the first panel, Home. Returns the name actually shown.
  showRenderable(name) {
    this.show(name)
    const panel = this.panelTargets.find((p) => p.dataset.tabName === name)
    if (!panel || getComputedStyle(panel).display !== "none") return name

    this.show(this.panelNames()[0])
    return this.panelNames()[0]
  }

  hashName() {
    const hash = window.location.hash.replace("#", "")
    return this.panelNames().includes(hash) ? hash : null
  }

  serverPanel() {
    const open = this.panelTargets.find((p) => !p.hidden)
    return (open || this.panelTargets[0])?.dataset.tabName
  }

  panelNames() {
    return this.panelTargets.map((p) => p.dataset.tabName)
  }
}
