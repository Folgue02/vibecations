import { Controller } from "@hotwired/stimulus"
import L from "leaflet"

// Renders a Leaflet map from data attributes: a tile URL + attribution (the
// provider, kept swappable in MapsHelper) and a list of markers. With one
// marker it centres on it; with several it fits them all in view.
//
// A ResizeObserver handles the map living inside a hidden tab: Leaflet can't
// size or fit-bounds a 0×0 container, so we (re)fit the first time the element
// has a real size and invalidate on every resize.
export default class extends Controller {
  static values = {
    tileUrl: String,
    attribution: String,
    markers: { type: Array, default: [] },
    zoom: { type: Number, default: 14 }
  }

  connect() {
    // Turbo can restore a cached DOM where Leaflet already initialised this
    // element — reset it so re-initialising is clean.
    if (this.element._leaflet_id) {
      delete this.element._leaflet_id
      this.element.innerHTML = ""
    }

    this.map = L.map(this.element, { scrollWheelZoom: false })
    L.tileLayer(this.tileUrlValue, { attribution: this.attributionValue, maxZoom: 19 }).addTo(this.map)

    this.latlngs = []
    for (const point of this.markersValue) {
      const marker = L.marker([point.lat, point.lng], { icon: this.buildIcon(point) }).addTo(this.map)
      if (point.label) marker.bindPopup(this.popupHtml(point))
      this.latlngs.push([point.lat, point.lng])
    }

    // A safe initial view for any container size; the real framing happens in
    // fit() once the element is measurable.
    if (this.latlngs.length >= 1) this.map.setView(this.latlngs[0], this.zoomValue)
    else this.map.setView([20, 0], 2)
    this.fitted = this.latlngs.length <= 1

    this.observer = new ResizeObserver(() => this.onResize())
    this.observer.observe(this.element)
  }

  disconnect() {
    this.observer?.disconnect()
    this.map?.remove()
  }

  onResize() {
    if (!this.map || this.element.clientWidth === 0) return
    this.map.invalidateSize()
    if (!this.fitted) {
      this.map.fitBounds(this.latlngs, { padding: [30, 30], maxZoom: 15 })
      this.fitted = true
    }
  }

  buildIcon(point) {
    return L.divIcon({
      className: "",
      html: `<div class="map-pin" style="background:${point.color || "#4f46e5"}">${point.emoji || ""}</div>`,
      iconSize: [26, 26],
      iconAnchor: [13, 13],
      popupAnchor: [0, -14]
    })
  }

  popupHtml(point) {
    const name = this.escape(point.label)
    const label = point.url ? `<a href="${point.url}" class="font-medium link-accent">${name}</a>` : name
    // point.directions is trusted server-rendered HTML (see MapsHelper#marker_directions).
    return point.directions ? `${label}${point.directions}` : label
  }

  escape(text) {
    const el = document.createElement("div")
    el.textContent = text
    return el.innerHTML
  }
}
