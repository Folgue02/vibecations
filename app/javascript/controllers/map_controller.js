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
    wheel: { type: String, default: "none" },
    // Group pins that land on top of each other. Off for the small maps inside
    // cards, which show one point each and have nothing to group.
    cluster: { type: Boolean, default: false }
  }

  // How close two pins have to be, in screen pixels, before they read as one
  // blob rather than two things. Roughly a pin's own width — grouping is by
  // *screen* distance, so the same two points separate as you zoom in.
  static CLUSTER_RADIUS = 34

  // Where spidered pins sit around their cluster's centre.
  static SPIDER_RADIUS = 34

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
    // Attribution collapsed behind an ⓘ. What must stay is the *credit* —
    // OpenStreetMap's data is ODbL, which requires attributing contributors, and
    // MapTiler's terms require theirs — not a permanent bar across the map. One
    // tap reveals both, which is how every map app does it.
    //
    // Leaflet's own "Leaflet" prefix is dropped: the library is BSD-2 and asks
    // for credit as a courtesy, not as a condition.
    this.map.attributionControl.setPrefix(false)
    L.tileLayer(this.tileUrlValue, { attribution: this.attributionValue, maxZoom: 19 }).addTo(this.map)
    this.#collapseAttribution()

    this.latlngs = []
    // Kept parallel to markersValue so #showOnly can address them by index.
    this.markers = []
    for (const point of this.markersValue) {
      const marker = L.marker([point.lat, point.lng], { icon: this.buildIcon(point) })
      // autoPanPadding, not z-index: the floating chrome sits over the map at a
      // higher layer, and Leaflet's popup pane lives inside a transformed
      // stacking context it cannot escape. So the map moves instead — the
      // bubble is panned clear of the filter chips above and the day scrubber
      // below rather than fighting them for the same pixels.
      if (point.label) {
        marker.bindPopup(this.popupHtml(point), {
          autoPanPaddingTopLeft: L.point(16, this.chromeTop),
          autoPanPaddingBottomRight: L.point(16, this.chromeBottom),
          closeButton: true,
          maxWidth: 300,
          minWidth: 300
        })
      }
      // Its real place, kept because spidering moves a marker off it temporarily.
      marker.home = marker.getLatLng()
      this.latlngs.push([point.lat, point.lng])
      this.markers.push(marker)
    }

    // Everything is visible until the Map tab's filter says otherwise.
    this.visible = new Set(this.markers.map((_, index) => index))
    this.clusters = []
    this.spidered = null

    // A safe initial view for any container size; the real framing happens in
    // fit() once the element is measurable.
    if (this.latlngs.length >= 1) this.map.setView(this.latlngs[0], this.zoomValue)
    else this.map.setView([20, 0], 2)
    this.fitted = this.latlngs.length <= 1

    // Only now: grouping projects lat/lng to screen points, which a map with no
    // view yet cannot do.
    this.draw()

    // Publish the zoom on the element. Leaflet keeps tiles from the previous
    // level around while it settles, so reading the level off a tile URL is
    // unreliable — this is the map's own answer, and it makes an otherwise
    // opaque third-party widget observable from the outside.
    this.element.dataset.zoom = this.map.getZoom()
    this.map.on("zoomend", () => {
      this.element.dataset.zoom = this.map.getZoom()
      // Grouping is by screen distance, so a new zoom is a new answer — and a
      // spider opened at the old one no longer describes anything.
      this.spidered = null
      this.draw()
    })
    // Tapping the map itself puts an open spider away, the same way tapping
    // outside a menu closes it.
    this.map.on("click", () => {
      if (!this.spidered) return

      this.spidered = null
      this.draw()
    })

    this.observer = new ResizeObserver(() => this.onResize())
    this.observer.observe(this.element)
  }

  disconnect() {
    this.me?.remove()
    this.meAccuracy?.remove()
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
      // The fit changed the projection, so who groups with whom changed too.
      this.draw()
    }
  }

  // Public API for the Map tab's filter: `keep` is a Set of indices into
  // markersValue. It records *what may be shown* — what actually goes on the map
  // is #draw's business, since a hidden pin can change how the rest group.
  //
  // Never re-fits the view: the map jumping under you every time you nudge the
  // day range is worse than a pin being off screen.
  showOnly(keep, { route = false } = {}) {
    if (!this.map) return

    this.visible = keep
    this.routeMode = route
    this.spidered = null
    this.draw()
  }

  // Puts the right things on the map: lone pins as themselves, crowds as a
  // cluster disc, and one opened cluster as its members fanned out.
  //
  // Trips cluster because a stay, the place it sits in and an activity nearby
  // genuinely share an address — so this is the normal case, not an edge case.
  draw() {
    if (!this.map) return

    this.clusters.forEach((disc) => this.map.removeLayer(disc))
    this.clusters = []
    if (this.route) {
      this.map.removeLayer(this.route)
      this.route = null
    }
    this.markers.forEach((marker) => {
      marker.setLatLng(marker.home)
      if (this.map.hasLayer(marker)) this.map.removeLayer(marker)
    })

    const shown = [ ...this.visible ].filter((i) => i < this.markers.length)
    if (!this.clusterValue) {
      shown.forEach((i) => this.markers[i].addTo(this.map))
      return
    }

    this.#drawRoute(shown)

    for (const group of this.#group(shown)) {
      if (group.length === 1) {
        this.markers[group[0]].addTo(this.map)
      } else if (this.spidered === group.join(",")) {
        this.#fanOut(group)
      } else {
        this.#addDisc(group)
      }
    }
  }

  // The shape of one day: its stops, in the order you reach them.
  //
  // Only ever for a single selected day — a line across a whole trip is
  // spaghetti, and drawing it would say nothing. It answers a question the pins
  // cannot: not *what* is on this day, but what the day asks of people. Each leg
  // carries its own distance as a plain fact; whether 28km between two things is
  // a problem depends on whether you are driving, and the app does not know that.
  #drawRoute(shown) {
    if (!this.routeMode) return

    const stops = shown
      .filter((i) => this.markersValue[i].route)
      .sort((a, b) => this.markersValue[a].from - this.markersValue[b].from)
    if (stops.length < 2) return

    const path = stops.map((i) => this.markers[i].home)
    // Read the accent from the element so the line belongs to the theme — and
    // stays legible on both the light and the dark basemap.
    const accent = getComputedStyle(this.element).getPropertyValue("--accent").trim() || "#4f46e5"

    this.route = L.polyline(path, {
      color: accent, weight: 3, opacity: 0.75, dashArray: "6 6", interactive: false
    }).addTo(this.map)
    // Under the pins: it is context for them, not a thing to read over them.
    this.route.bringToBack()

    this.#labelLegs(path, accent)
  }

  // A distance per leg, stated and not judged. Whether 28km between two things
  // is a problem depends on whether you are driving, and the app has no idea —
  // so it reports the number and leaves the conclusion to the reader.
  #labelLegs(path, accent) {
    for (let index = 0; index < path.length - 1; index++) {
      const from = path[index]
      const to = path[index + 1]
      const metres = from.distanceTo(to)
      if (metres < 150) continue // two things at one address: nothing to say

      const middle = this.map.layerPointToLatLng(
        this.map.latLngToLayerPoint(from).add(this.map.latLngToLayerPoint(to)).divideBy(2)
      )
      const label = L.marker(middle, {
        interactive: false,
        icon: L.divIcon({
          className: "",
          html: `<span class="map-leg" style="color:${accent}">${this.#distance(metres)}</span>`,
          iconSize: [ 0, 0 ]
        })
      }).addTo(this.map)

      // Tracked with the clusters so #draw clears it on the next pass, like
      // everything else it owns.
      this.clusters.push(label)
    }
  }

  #distance(metres) {
    if (metres < 1000) return `${Math.round(metres / 10) * 10} m`

    const km = metres / 1000
    return `${km < 10 ? km.toFixed(1) : Math.round(km)} km`
  }

  // Groups by *screen* distance, not by data: two things 40m apart are one dot
  // at city zoom and separate once you zoom into the street. Trip-sized (tens of
  // pins), so a plain sweep beats pulling in a quadtree — which is the whole
  // reason this isn't leaflet.markercluster.
  #group(indices) {
    const groups = []
    const points = new Map(indices.map((i) => [ i, this.map.latLngToLayerPoint(this.markers[i].home) ]))

    for (const index of indices) {
      const at = points.get(index)
      const near = groups.find((g) => at.distanceTo(points.get(g[0])) < this.constructor.CLUSTER_RADIUS)
      near ? near.push(index) : groups.push([ index ])
    }
    return groups
  }

  // The disc: a count ringed by the colours of what is inside it, so "a stay and
  // two activities" is readable before you touch it.
  #addDisc(group) {
    const at = this.#centre(group)
    const step = 100 / group.length
    const ring = group
      .map((i, n) => `${this.markersValue[i].color} ${n * step}% ${(n + 1) * step}%`)
      .join(",")

    const disc = L.marker(at, {
      icon: L.divIcon({
        className: "",
        html: `<div class="map-cluster" style="background:conic-gradient(${ring})">` +
              `<span class="map-cluster-count">${group.length}</span></div>`,
        iconSize: [ 38, 38 ],
        iconAnchor: [ 19, 19 ]
      })
    })

    // Identical coordinates cannot be spidered apart meaningfully — there is no
    // "apart" — so those stack into one popup instead, each row with its own
    // link and directions.
    if (this.#stacked(group)) disc.bindPopup(this.#stackHtml(group), { maxWidth: 260 })
    else disc.on("click", () => { this.spidered = group.join(","); this.draw() })

    disc.addTo(this.map)
    this.clusters.push(disc)
  }

  // Spidering is a state, not a gesture you hold: the pins stay apart until you
  // tap the map. Zooming cannot do this job — at any zoom, identical or
  // near-identical coordinates stay on top of each other.
  #fanOut(group) {
    const centre = this.map.latLngToLayerPoint(this.#centre(group))
    group.forEach((index, n) => {
      const angle = (2 * Math.PI * n) / group.length - Math.PI / 2
      const point = centre.add([
        Math.cos(angle) * this.constructor.SPIDER_RADIUS,
        Math.sin(angle) * this.constructor.SPIDER_RADIUS
      ])
      this.markers[index].setLatLng(this.map.layerPointToLatLng(point)).addTo(this.map)
    })
  }

  #centre(group) {
    const lat = group.reduce((sum, i) => sum + this.markers[i].home.lat, 0) / group.length
    const lng = group.reduce((sum, i) => sum + this.markers[i].home.lng, 0) / group.length
    return L.latLng(lat, lng)
  }

  #stacked(group) {
    const first = this.markers[group[0]].home
    return group.every((i) => Math.abs(this.markers[i].home.lat - first.lat) < 1e-7 &&
                              Math.abs(this.markers[i].home.lng - first.lng) < 1e-7)
  }

  #stackHtml(group) {
    // Several things at one address: list them rather than pick one. Each row is
    // server-rendered (point.row); only the shell is assembled here.
    const points = group.map((i) => this.markersValue[i])
    if (points.every((point) => point.row)) {
      const bars = points.map((point) => `<span style="background:${point.color}"></span>`).join("")
      return `<div class="pin is-stack">
                <span class="pin-bar is-split">${bars}</span>
                <div class="pin-body">
                  <div class="pin-head">
                    <span class="pin-tile is-count">${points.length}</span>
                    <span class="min-w-0 flex-1">
                      <span class="pin-kind">${points.length} things here</span>
                    </span>
                  </div>
                  <div class="pin-rows">${points.map((point) => point.row).join("")}</div>
                </div>
              </div>`
    }

    const rows = group.map((i) => `<div class="map-stack-row">${this.popupHtml(this.markersValue[i])}</div>`)
    return `<p class="caps-label mb-1">${group.length} at this address</p>${rows.join("")}`
  }

  // Public API for the Map tab's "locate me" button.
  //
  // Mid-trip the question stops being "what did we plan" and becomes "how far is
  // that from here", and no amount of pins answers it. Browser-only: the
  // position is never sent anywhere, which is also why it is asked for on a tap
  // rather than on load — a map that demands your location to open is a map
  // people close.
  locate() {
    if (!this.map || !navigator.geolocation) return

    this.element.dataset.locating = ""
    navigator.geolocation.getCurrentPosition(
      (position) => this.#placeMe(position.coords),
      () => { delete this.element.dataset.locating; this.element.dataset.locateFailed = "" },
      { enableHighAccuracy: true, timeout: 8000, maximumAge: 30000 }
    )
  }

  #placeMe({ latitude, longitude, accuracy }) {
    delete this.element.dataset.locating
    delete this.element.dataset.locateFailed
    const at = L.latLng(latitude, longitude)

    this.me?.remove()
    this.meAccuracy?.remove()
    // The circle is the honest part: a phone indoors can be a hundred metres out,
    // and a bare dot would claim a precision it does not have.
    this.meAccuracy = L.circle(at, {
      radius: accuracy, color: "#0891b2", weight: 1, opacity: 0.5,
      fillColor: "#0891b2", fillOpacity: 0.12, interactive: false
    }).addTo(this.map)
    this.me = L.marker(at, {
      icon: L.divIcon({ className: "", html: '<span class="map-me"></span>',
                        iconSize: [ 18, 18 ], iconAnchor: [ 9, 9 ] })
    }).addTo(this.map)

    // Pan, don't zoom: the reader chose the zoom, and yanking it to street level
    // hides the plan they were looking at.
    this.map.panTo(at)
  }

  // Public API for the Map tab's list: bring a marker into view and say which
  // one it is. Pans rather than zooms — the reader chose the zoom.
  focusMarker(index) {
    const marker = this.markers?.[index]
    if (!marker || !this.map) return

    // The pin may be inside a cluster right now, in which case it isn't on the
    // map at all. Open its group first, so a name in the list always leads
    // somewhere.
    if (this.clusterValue && !this.map.hasLayer(marker)) {
      const group = this.#group([ ...this.visible ]).find((g) => g.includes(index))
      if (group && group.length > 1) {
        this.spidered = group.join(",")
        this.draw()
      }
    }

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

  // How much of the map the floating chrome covers, measured rather than
  // guessed: the scrubber's height changes with the month rail and the preset
  // row, and any fixed number here is a bug waiting for the next thing we add.
  get chromeTop() {
    const chips = this.element.closest(".map-stage")?.querySelector(".map-types")
    return chips ? Math.round(chips.getBoundingClientRect().height) + 24 : 24
  }

  get chromeBottom() {
    const dock = this.element.closest(".map-stage")?.querySelector(".map-dock")
    return dock ? Math.round(dock.getBoundingClientRect().height) + 24 : 24
  }

  // Fold the credit behind an (i).
  //
  // The toggle is a *sibling* of Leaflet's attribution control, not a child:
  // that control rewrites its own innerHTML on every `layeradd`, so anything
  // put inside it vanishes the moment the markers go on. Took a while to see,
  // because the class survived and only the button disappeared.
  #collapseAttribution() {
    const box = this.map.attributionControl.getContainer()
    if (!box || !box.parentElement) return

    box.classList.add("map-credit")
    const toggle = document.createElement("button")
    toggle.type = "button"
    toggle.className = "map-credit-toggle leaflet-control"
    toggle.textContent = "i"
    toggle.setAttribute("aria-label", "Map credits")
    toggle.setAttribute("aria-expanded", "false")

    const setOpen = (open) => {
      box.classList.toggle("is-open", open)
      toggle.setAttribute("aria-expanded", String(open))
    }
    // Leaflet listens on the map container, so a plain stopPropagation isn't
    // enough — the map's own click fires and closes the panel in the same
    // gesture that opened it.
    L.DomEvent.disableClickPropagation(toggle)
    toggle.addEventListener("click", () => setOpen(!box.classList.contains("is-open")))
    box.parentElement.insertBefore(toggle, box)
    this.map.on("click", () => setOpen(false))
  }

  popupHtml(point) {
    // Server-rendered when the payload carries one (the Map tab). The little
    // maps on event and stay cards still use the plain name + directions.
    if (point.popup) return point.popup

    const name = this.escape(point.label)
    // data-turbo-frame="modal": these addresses are overlays, and following one
    // as a normal navigation lands on the *trip page* with that tab open — so
    // tapping a pin on the Map threw you out to Events. Into the modal frame it
    // is a sheet over the map you were reading.
    const label = point.url
      ? `<a href="${point.url}" data-turbo-frame="modal" class="font-medium link-accent">${name}</a>`
      : name
    // point.directions is trusted server-rendered HTML (see MapsHelper#marker_directions).
    return point.directions ? `${label}${point.directions}` : label
  }

  escape(text) {
    const el = document.createElement("div")
    el.textContent = text
    return el.innerHTML
  }
}
