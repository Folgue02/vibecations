import { Controller } from "@hotwired/stimulus"

// Autocomplete for a location field. As you type it queries the /geocode proxy
// and shows place suggestions; picking one fills the text field and the hidden
// latitude/longitude used for the map. Editing the text afterwards clears the
// coordinates, so we never keep a pin that no longer matches the text.
export default class extends Controller {
  static targets = ["input", "results", "latitude", "longitude"]
  static values = { url: String }

  connect() {
    this.debounced = null
  }

  search() {
    // Free typing invalidates a previously picked place.
    this.clearCoordinates()
    clearTimeout(this.debounced)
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

  choose(place) {
    this.inputTarget.value = place.label
    this.latitudeTarget.value = place.latitude
    this.longitudeTarget.value = place.longitude
    this.close()
  }

  clearCoordinates() {
    this.latitudeTarget.value = ""
    this.longitudeTarget.value = ""
  }

  close() {
    this.resultsTarget.hidden = true
    this.resultsTarget.innerHTML = ""
  }
}
