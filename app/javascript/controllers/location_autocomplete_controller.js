import { Controller } from "@hotwired/stimulus"
import L from "leaflet"
import { collapseAttribution } from "controllers/map_credit"

// A location field: a **name** you own, and a **point** on the earth. Two things,
// not one — which is the whole design (docs/history/LOCATION_PICKER_PLAN.md).
//
// This controller used to clear the coordinates on every keystroke, because one
// text field held both meanings and they could contradict each other. They are
// separate now, so:
//
//   * typing is **relabelling** and never touches the pin,
//   * a pin never writes in the text field,
//   * accepting a search suggestion replaces both — the one deliberate
//     re-decision, and the only destructive path left.
//
// It does three jobs: search-as-you-type, a map you can point at, and saying
// which of the four states the field is in.
export default class extends Controller {
  static targets = [ "input", "results", "latitude", "longitude",
                     "pick", "pickLabel", "picker", "map", "coords",
                     "pinnedRow", "pinnedTitle", "pinnedMeta", "textOnlyRow",
                     "nearest", "suggest", "suggestText" ]
  static values = {
    url: String, reverseUrl: String, tileUrl: String, attribution: String,
    height: { type: Number, default: 238 },
    seed: { type: Array, default: [] }
  }

  connect() {
    this.debounced = null
    this.paint()
  }

  disconnect() {
    clearTimeout(this.debounced)
    this.map?.remove()
  }

  // ---- The name -----------------------------------------------------------

  search() {
    clearTimeout(this.debounced)
    // Deliberately does NOT clear the coordinates: editing the text is
    // relabelling a place, not moving it.
    this.paint()
    const query = this.inputTarget.value.trim()
    if (query.length < 2) return this.close()
    this.debounced = setTimeout(() => this.fetchResults(query), 250)
  }

  async fetchResults(query) {
    try {
      const response = await fetch(`${this.urlValue}?q=${encodeURIComponent(query)}`, {
        headers: { Accept: "application/json" }
      })
      if (!response.ok) return this.close()
      this.render(await response.json())
    } catch {
      this.close()
    }
  }

  render(places) {
    if (!places.length) return this.close()
    this.resultsTarget.innerHTML = ""
    for (const place of places) {
      const li = document.createElement("li")
      li.className = "mention-option"
      li.textContent = place.label
      li.addEventListener("mousedown", (e) => {
        e.preventDefault() // fire before the input's blur
        this.choose(place)
      })
      this.resultsTarget.appendChild(li)
    }
    this.resultsTarget.hidden = false
  }

  // The one path that replaces the name *and* the point: picking a suggestion is
  // a decision about both.
  choose(place) {
    this.inputTarget.value = place.label
    // Remembered so the row can tell "this is still the place I searched for"
    // from "I have given it my own name since".
    this.searchLabel = place.label
    this.setPin(place.latitude, place.longitude, "search")
    this.close()
  }

  close() {
    this.resultsTarget.hidden = true
    this.resultsTarget.innerHTML = ""
  }

  // ---- The point ----------------------------------------------------------

  togglePicker() {
    this.pickerTarget.hidden ? this.openPicker() : this.closePicker()
  }

  openPicker() {
    // Two of these can live on one screen (the travel form's arrival and
    // departure). Two open panels would be two crosshairs and one "Use this
    // spot" each, with nothing saying which is which — so the constraint becomes
    // the rule: opening one closes the other.
    this.closeSiblings()
    this.pickerTarget.hidden = false
    this.pickTarget.setAttribute("aria-expanded", "true")
    // On a phone the panel is a step that takes the sheet over, so the page
    // behind it must not scroll away underneath.
    document.documentElement.classList.add("picking-a-place")
    this.buildMap()
  }

  closeSiblings() {
    const form = this.element.closest("form") || document
    for (const field of form.querySelectorAll(".location-field")) {
      if (field === this.element) continue

      const picker = field.querySelector("[data-location-autocomplete-target='picker']")
      if (picker && !picker.hidden) {
        picker.hidden = true
        field.querySelector("[data-location-autocomplete-target='pick']")
             ?.setAttribute("aria-expanded", "false")
      }
    }
  }

  closePicker() {
    this.pickerTarget.hidden = true
    this.pickTarget.setAttribute("aria-expanded", "false")
    document.documentElement.classList.remove("picking-a-place")
  }

  buildMap() {
    if (this.map) {
      this.map.invalidateSize()
      return
    }

    this.mapTarget.style.height = `${this.heightValue}px`
    this.map = L.map(this.mapTarget, { zoomControl: false })
    L.control.zoom({ position: "topright" }).addTo(this.map)
    L.tileLayer(this.tileUrlValue, { attribution: this.attributionValue, maxZoom: 19 }).addTo(this.map)
    // The credit is required on every map showing these tiles, not just the big
    // one — this map used to carry none at all. Folded behind an (i), as there.
    collapseAttribution(this.map)

    const sibling = this.siblingPin()
    this.map.setView(this.startingPoint(),
                     this.pinned() || sibling ? 16 : (this.seedValue.length ? 12 : 2))

    // The other leg's pin, shown but not touchable: it is context for this
    // decision, not a thing to move.
    if (sibling) {
      L.circleMarker(sibling, {
        radius: 7, color: "#0891b2", weight: 2.5, fillColor: "#0891b2", fillOpacity: 0.35,
        interactive: false
      }).addTo(this.map)
    }
    // Tapping moves the crosshair; it never decides. The commit is the button.
    this.map.on("move", () => this.showCoords())
    this.map.on("click", (event) => this.map.panTo(event.latlng))
    // Leaflet cannot size a map inside a panel that was hidden a moment ago.
    requestAnimationFrame(() => { this.map.invalidateSize(); this.showCoords() })
  }

  // Where the map opens, in order of how much it knows: this field's own pin;
  // then a sibling field's pin on the same form — leaving from where you landed
  // is the common case, so the departure map opens on the arrival; then the
  // trip's own centre of gravity; then the world, because a picker that opens
  // somewhere arbitrary is worse than one that admits it does not know.
  startingPoint() {
    if (this.pinned()) return [ Number(this.latitudeTarget.value), Number(this.longitudeTarget.value) ]

    const sibling = this.siblingPin()
    if (sibling) return sibling
    if (this.seedValue.length === 2) return this.seedValue

    return [ 20, 0 ]
  }

  siblingPin() {
    const form = this.element.closest("form")
    if (!form) return null

    for (const field of form.querySelectorAll(".location-field")) {
      if (field === this.element) continue

      const lat = field.querySelector("[data-location-autocomplete-target='latitude']")?.value
      const lng = field.querySelector("[data-location-autocomplete-target='longitude']")?.value
      if (lat && lng) return [ Number(lat), Number(lng) ]
    }
    return null
  }

  showCoords() {
    if (!this.hasCoordsTarget || !this.map) return

    const at = this.map.getCenter()
    this.coordsTarget.textContent = this.format(at.lat, at.lng)
    this.askWhatIsHere(at)
  }

  // What is at the crosshair, debounced — the map fires `move` continuously, and
  // a lookup per frame would hammer the proxy for an answer nobody reads until
  // they stop.
  askWhatIsHere(at) {
    clearTimeout(this.reverseTimer)
    if (!this.hasNearestTarget) return

    this.nearestTarget.textContent = ""
    this.reverseTimer = setTimeout(async () => {
      const place = await this.lookUp(at.lat, at.lng)
      // Only if the map has not moved on since we asked.
      if (!this.map || this.map.getCenter().distanceTo(at) > 1) return

      this.nearest = place?.label || null
      this.nearestTarget.textContent = this.nearest ? `Nearest · ${this.nearest} · ` : ""
    }, 400)
  }

  async lookUp(lat, lng) {
    try {
      const response = await fetch(`${this.reverseUrlValue}?lat=${lat}&lng=${lng}`,
                                   { headers: { Accept: "application/json" } })
      if (!response.ok) return null

      const place = await response.json()
      return place.label ? place : null
    } catch {
      return null
    }
  }

  // The reader accepts the street as a name, or ignores the chip. Either way the
  // pin already captions itself — declining costs nothing.
  acceptName() {
    if (!this.nearest) return

    this.inputTarget.value = this.nearest
    this.source = "named"
    this.dismissedSuggestion = true
    this.paint()
  }

  // The crosshair is fixed at the centre and never moves — you move the world
  // under it, so you are never aiming beneath your own finger.
  commitPin() {
    const at = this.map.getCenter()
    this.pinnedNearest = this.nearest
    this.dismissedSuggestion = false
    this.setPin(at.lat, at.lng, "pin")
    this.closePicker()
  }

  clearPin() {
    this.latitudeTarget.value = ""
    this.longitudeTarget.value = ""
    this.source = null
    this.paint()
  }

  locateMe() {
    if (!navigator.geolocation || !this.map) return

    navigator.geolocation.getCurrentPosition(
      ({ coords }) => this.map.setView([ coords.latitude, coords.longitude ], 16),
      () => {},
      { enableHighAccuracy: true, timeout: 8000 }
    )
  }

  setPin(lat, lng, source) {
    this.latitudeTarget.value = lat
    this.longitudeTarget.value = lng
    this.source = source
    this.paint()
  }

  // ---- Which of the four states this is ------------------------------------

  pinned() {
    return this.latitudeTarget.value !== "" && this.longitudeTarget.value !== ""
  }

  paint() {
    const pinned = this.pinned()
    const named = this.inputTarget.value.trim() !== ""

    this.pinnedRowTarget.hidden = !pinned
    // A hollow slot, not a warning: plenty of locations are free text, and none
    // of them are mistakes.
    this.textOnlyRowTarget.hidden = pinned || !named
    if (this.hasPickLabelTarget) this.pickLabelTarget.textContent = pinned ? "Pinned" : "Map"
    this.element.classList.toggle("is-pinned", pinned)

    if (!pinned) return

    // "Pinned from search" only while the name is still the one the search gave
    // it. Type your own words over it and it becomes yours — which is the point
    // of splitting the label from the location in the first place.
    const untouched = this.source === "search" && this.inputTarget.value.trim() === this.searchLabel
    this.pinnedTitleTarget.textContent =
      untouched ? "Pinned from search" : named ? "Pinned here · you named it" : "Pinned here"
    this.pinnedMetaTarget.textContent =
      `${this.format(this.latitudeTarget.value, this.longitudeTarget.value)} · shows on the trip map`

    // An unnamed pin captions itself with whatever was nearest, and offers that
    // as a name once.
    if (!named && this.pinnedNearest) this.pinnedTitleTarget.textContent = `Pinned here · ${this.pinnedNearest}`
    if (this.hasSuggestTarget) {
      const offer = !named && this.pinnedNearest && !this.dismissedSuggestion
      this.suggestTarget.hidden = !offer
      if (offer) this.suggestTextTarget.textContent = `Name it “${this.pinnedNearest}”?`
    }
  }

  format(lat, lng) {
    return `${Number(lat).toFixed(4)}, ${Number(lng).toFixed(4)}`
  }
}
