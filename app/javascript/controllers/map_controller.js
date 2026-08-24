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
    zoom: { type: Number, default: 14 },
    // The Map tab floats its type chips in the top-left, where Leaflet puts the
    // zoom control by default — so that map moves it rather than stacking them.
    zoomPosition: { type: String, default: "topleft" },
    // How the wheel behaves. "none" (the default) leaves it to the page, which is
    // right for a small map inside a card — it must not eat the page's scroll.
    // "pan" is the full-page behaviour: see #panOnWheel.
    wheel: { type: String, default: "none" }
  }

  connect() {
    // Turbo can restore a cached DOM where Leaflet already initialised this
    // element — reset it so re-initialising is clean.
    if (this.element._leaflet_id) {
      delete this.element._leaflet_id
      this.element.innerHTML = ""
    }

    // Leaflet's own wheel-zoom stays off in both modes: "none" leaves the wheel
    // to the page, and "pan" needs to tell scrolling and pinching apart, which
    // Leaflet does not do.
    this.map = L.map(this.element, { scrollWheelZoom: false, zoomControl: false })
    L.control.zoom({ position: this.zoomPositionValue }).addTo(this.map)
    if (this.wheelValue === "pan") this.#panOnWheel()
    L.tileLayer(this.tileUrlValue, { attribution: this.attributionValue, maxZoom: 19 }).addTo(this.map)

    this.latlngs = []
    // Kept parallel to markersValue so #showOnly can address them by index.
    this.markers = []
    for (const point of this.markersValue) {
      const marker = L.marker([point.lat, point.lng], { icon: this.buildIcon(point) }).addTo(this.map)
      if (point.label) marker.bindPopup(this.popupHtml(point))
      this.latlngs.push([point.lat, point.lng])
      this.markers.push(marker)
    }

    // A safe initial view for any container size; the real framing happens in
    // fit() once the element is measurable.
    if (this.latlngs.length >= 1) this.map.setView(this.latlngs[0], this.zoomValue)
    else this.map.setView([20, 0], 2)
    this.fitted = this.latlngs.length <= 1

    // Publish the zoom on the element. Leaflet keeps tiles from the previous
    // level around while it settles, so reading the level off a tile URL is
    // unreliable — this is the map's own answer, and it makes an otherwise
    // opaque third-party widget observable from the outside.
    this.element.dataset.zoom = this.map.getZoom()
    this.map.on("zoomend", () => { this.element.dataset.zoom = this.map.getZoom() })

    this.observer = new ResizeObserver(() => this.onResize())
    this.observer.observe(this.element)
  }

  disconnect() {
    this.observer?.disconnect()
    this.element.removeEventListener("wheel", this.onWheel)
    this.map?.remove()
  }

  // A full-page map should behave like every other full-page map: two fingers
  // move the map, pinching zooms it. Leaflet's scrollWheelZoom maps *any* wheel
  // event to zoom, which on a trackpad means you cannot pan at all without
  // click-dragging.
  //
  // The distinction is one flag: browsers deliver a trackpad pinch (and ctrl +
  // wheel) as a wheel event with ctrlKey set, and an ordinary two-finger scroll
  // without it. deltaX is real on a trackpad, so horizontal scrolling pans too.
  #panOnWheel() {
    this.onWheel = (event) => {
      event.preventDefault()
      if (event.ctrlKey) {
        // Zoom about the pointer, not the centre, so the thing under your
        // fingers stays under them.
        const at = this.map.mouseEventToContainerPoint(event)
        this.map.setZoomAround(at, this.map.getZoom() - event.deltaY * 0.01)
      } else {
        this.map.panBy([ event.deltaX, event.deltaY ], { animate: false })
      }
    }
    // Not passive: panning and zooming both have to stop the page doing its own
    // thing with the gesture.
    this.element.addEventListener("wheel", this.onWheel, { passive: false })
  }

  onResize() {
    if (!this.map || this.element.clientWidth === 0) return
    this.map.invalidateSize()
    if (!this.fitted) {
      this.map.fitBounds(this.latlngs, { padding: [30, 30], maxZoom: 15 })
      this.fitted = true
    }
  }

  // Public API for the Map tab's filter: `keep` is a Set of indices into
  // markersValue. Adds and removes layers rather than rebuilding them, and does
  // NOT re-fit the view — the map jumping under you every time you nudge the day
  // range is worse than a pin being off screen.
  showOnly(keep) {
    if (!this.map) return
    this.markers.forEach((marker, index) => {
      const wanted = keep.has(index)
      const shown = this.map.hasLayer(marker)
      if (wanted && !shown) marker.addTo(this.map)
      else if (!wanted && shown) this.map.removeLayer(marker)
    })
  }

  // Public API for the Map tab's list: bring a marker into view and say which
  // one it is. Pans rather than zooms — the reader chose the zoom.
  focusMarker(index) {
    const marker = this.markers?.[index]
    if (!marker || !this.map) return

    this.map.panTo(marker.getLatLng())
    marker.openPopup()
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
