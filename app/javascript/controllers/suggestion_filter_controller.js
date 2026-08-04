import { Controller } from "@hotwired/stimulus"

// A 3-way filter over a list of itinerary rows: All / Approved / Suggestions.
// Each row carries data-kind ("event" for a card, "divider" for a day/time
// marker) and, for events, data-suggested + data-day. Hiding cards can orphan a
// day marker, so after filtering we hide any divider whose day has no visible
// card.
export default class extends Controller {
  static targets = ["row", "tab"]

  show(event) {
    const mode = event.currentTarget.dataset.mode
    this.tabTargets.forEach((t) =>
      t.classList.toggle("seg-btn-active", t.dataset.mode === mode)
    )

    this.rowTargets.forEach((row) => {
      if (row.dataset.kind !== "event") return
      const suggested = row.dataset.suggested === "true"
      row.hidden =
        (mode === "approved" && suggested) || (mode === "suggested" && !suggested)
    })

    const daysWithVisibleCard = new Set()
    this.rowTargets.forEach((row) => {
      if (row.dataset.kind === "event" && !row.hidden) daysWithVisibleCard.add(row.dataset.day)
    })
    this.rowTargets.forEach((row) => {
      if (row.dataset.kind === "divider") row.hidden = !daysWithVisibleCard.has(row.dataset.day)
    })
  }
}
