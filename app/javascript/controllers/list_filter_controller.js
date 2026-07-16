import { Controller } from "@hotwired/stimulus"

// Client-side filtering of a list. The query input filters item targets by
// their data-name (falling back to text content); an optional empty target is
// shown when nothing matches.
export default class extends Controller {
  static targets = ["query", "item", "empty"]

  filter() {
    const query = this.queryTarget.value.trim().toLowerCase()
    let visible = 0

    this.itemTargets.forEach((item) => {
      const name = (item.dataset.name || item.textContent).toLowerCase()
      const match = query === "" || name.includes(query)
      item.hidden = !match
      if (match) visible += 1
    })

    if (this.hasEmptyTarget) this.emptyTarget.hidden = visible > 0
  }
}
