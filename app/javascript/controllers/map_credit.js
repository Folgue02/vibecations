import L from "leaflet"

// Fold a map's credit behind an (i).
//
// The credit itself is required — OpenStreetMap's data is ODbL and MapTiler's
// terms ask for theirs — on *every* map showing those tiles, not just the big
// one. What isn't required is a permanent bar across the bottom, so one tap
// opens it.
//
// Shared by the Map tab and the location picker, which build their maps
// separately. Not a controller: a plain module, imported by both.
export function collapseAttribution(map) {
  // Leaflet's own "Leaflet" prefix goes: BSD-2 asks for credit as a courtesy,
  // not as a condition.
  map.attributionControl.setPrefix(false)

  const box = map.attributionControl.getContainer()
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
  // enough — the map's own click fires and closes the panel in the same gesture
  // that opened it.
  L.DomEvent.disableClickPropagation(toggle)
  toggle.addEventListener("click", () => setOpen(!box.classList.contains("is-open")))

  // A *sibling* of the attribution control, never a child: that control rewrites
  // its own innerHTML on every `layeradd`, so anything put inside it vanishes
  // the moment the markers go on.
  box.parentElement.insertBefore(toggle, box)
  map.on("click", () => setOpen(false))
}
