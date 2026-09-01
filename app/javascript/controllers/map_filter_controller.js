import { Controller } from "@hotwired/stimulus"

// The Map tab's two controls: which types are shown, and which days.
//
// Both filter the *same* set of markers, which all ship in the DOM — there is no
// server round-trip, so a filter change is a layer add/remove and nothing else.
//
// Intervals arrive as epoch milliseconds from MapsHelper, and the day cells carry
// their own boundaries, so nothing here parses a date. Time offsets are plain
// arithmetic on a number the server computed. (Doing day maths in the browser is
// how the chat day dividers once landed a day out — see UI_PATTERNS gotchas.)
export default class extends Controller {
  static targets = ["canvas", "type", "count", "day", "rangeLabel", "shown", "preset",
                    "list", "listToggle", "listCount", "row", "nowhere", "nowhereText",
                    "emptyRow"]
  static values = { groups: Array, unplotted: Array }

  connect() {
    this.markers = JSON.parse(this.canvasTarget.dataset.mapMarkersValue || "[]")
    this.off = new Set()
    this.from = 0
    this.to = Math.max(this.dayTargets.length - 1, 0)
    // Closed to begin with: the map is what the reader came for, and the list is
    // the follow-up question.
    this.listOpen = false
    // Which days and types are shown is the reader's decision, and it is written
    // into the DOM (aria-pressed, the counts, the range label) — all of which a
    // morph rewrites from a server that knows nothing about it. The state itself
    // lives on this controller and survives, so re-asserting it is enough. (See
    // UI_PATTERNS: a controller that owns DOM state must re-assert it after a
    // morph.)
    this.onMorph = () => this.reapply()
    document.addEventListener("turbo:morph", this.onMorph)
    this.refresh()
    this.revealStart()
  }

  disconnect() {
    document.removeEventListener("turbo:morph", this.onMorph)
  }

  // Put the reader's filter back on a freshly-morphed DOM, allowing for a trip
  // whose dates have since been narrowed under them.
  reapply() {
    const last = Math.max(this.dayTargets.length - 1, 0)
    this.from = Math.min(this.from, last)
    this.to = Math.min(this.to, last)
    this.refresh()
  }

  // The map's pins changed under us — someone else added a place, or removed
  // one. The rows and the day cells have already been morphed in by the time
  // this fires; only our copy of the marker list is stale.
  markersChanged(event) {
    this.markers = event.detail.markers
    this.reapply()
  }

  locate() {
    this.map()?.locate()
  }

  toggleList() {
    this.listOpen = !this.listOpen
    this.paintList(this.lastShown, this.lastNowhere)
  }

  toggleType(event) {
    const group = event.currentTarget.dataset.group
    this.off.has(group) ? this.off.delete(group) : this.off.add(group)
    this.refresh()
  }

  // One rule, no modes: a tap outside the range moves the nearer end to that day,
  // a tap inside collapses the range to it. That extends in both directions,
  // shrinks, and resets — the design's own version could only ever extend forward
  // from a single-day selection.
  pickDay(event) {
    const index = Number(event.currentTarget.dataset.index)
    if (index < this.from) this.from = index
    else if (index > this.to) this.to = index
    else { this.from = index; this.to = index }
    this.refresh()
  }

  // Shortcuts to ranges the cells can already express, which is why they sit
  // under the track rather than competing for the top line.
  pickPreset(event) {
    const today = this.todayIndex()
    const last = this.dayTargets.length - 1
    switch (event.currentTarget.dataset.preset) {
      case "whole": return this.apply(0, last)
      case "today": return this.apply(today, today)
      case "today-tomorrow": return this.apply(today, Math.min(today + 1, last))
    }
  }

  apply(from, to) {
    this.from = from
    this.to = to
    this.refresh()
    this.revealStart()
  }

  todayIndex() {
    return this.dayTargets.findIndex((cell) => cell.hasAttribute("data-today"))
  }

  refresh() {
    const [start, end] = this.window()
    const keep = new Set()
    const counts = {}
    this.groupsValue.forEach((g) => { counts[g] = 0 })

    this.markers.forEach((marker, index) => {
      // Overlap, not start: a stay that began before the range is still in it.
      if (marker.to < start || marker.from > end) return
      counts[marker.group] = (counts[marker.group] || 0) + 1
      if (!this.off.has(marker.group)) keep.add(index)
    })

    // Things in the filter the map has nowhere to draw. They pass exactly the
    // same test — they simply have no coordinates — so the list can admit them.
    const nowhere = this.unplottedValue.filter(
      (p) => p.to >= start && p.from <= end && !this.off.has(p.group)
    ).length

    // A route is only worth drawing for one day: a line across a whole trip is
    // spaghetti, and says nothing about what any day asks of people.
    this.map()?.showOnly(keep, { route: this.from === this.to && this.dayTargets.length > 0 })
    this.paintTypes(counts)
    this.paintDays()
    this.paintPresets()
    this.paintSummary(keep.size)
    this.paintRows(keep)
    this.paintList(keep.size, nowhere)
  }

  // The selected window, from the boundaries the day cells were given. With no
  // days (a trip with no dates yet) everything is in range.
  window() {
    if (this.dayTargets.length === 0) return [-Infinity, Infinity]

    return [Number(this.dayTargets[this.from].dataset.from),
            Number(this.dayTargets[this.to].dataset.to)]
  }

  paintTypes(counts) {
    this.typeTargets.forEach((button, i) => {
      const group = button.dataset.group
      button.setAttribute("aria-pressed", String(!this.off.has(group)))
      if (this.countTargets[i]) this.countTargets[i].textContent = counts[group] ?? 0
    })
  }

  paintDays() {
    this.dayTargets.forEach((cell, index) => {
      cell.setAttribute("aria-pressed", String(index >= this.from && index <= this.to))
    })
  }

  paintPresets() {
    const today = this.todayIndex()
    const last = this.dayTargets.length - 1
    const matches = {
      whole: this.from === 0 && this.to === last,
      today: today >= 0 && this.from === today && this.to === today,
      "today-tomorrow": today >= 0 && this.from === today && this.to === Math.min(today + 1, last)
    }
    this.presetTargets.forEach((chip) => {
      const key = chip.dataset.preset
      // A "Today" chip on a trip that starts in March is a control that does
      // nothing; and on the trip's last day "today + tomorrow" is just "today",
      // which is one chip too many.
      chip.hidden = key !== "whole" && (today < 0 || (key === "today-tomorrow" && today === last))
      chip.setAttribute("aria-pressed", String(matches[key]))
    })
  }

  // A long trip's cells scroll, so a selection made anywhere but by tapping —
  // the initial state, "Whole trip", the empty card's reset — can land off
  // screen. Nudge the track just far enough to show the range's start, and only
  // when it isn't already visible, so tapping a cell never yanks the row.
  revealStart() {
    const cell = this.dayTargets[this.from]
    if (!cell) return

    const track = cell.parentElement
    if (track.scrollWidth <= track.clientWidth) return

    const left = cell.offsetLeft - track.offsetLeft
    const right = left + cell.offsetWidth
    if (left < track.scrollLeft) track.scrollLeft = left - 8
    else if (right > track.scrollLeft + track.clientWidth) track.scrollLeft = right - track.clientWidth + 8
  }

  paintSummary(shown) {
    if (this.dayTargets.length === 0) return

    const first = this.dayTargets[this.from].dataset.label
    const last = this.dayTargets[this.to].dataset.label
    const whole = this.from === 0 && this.to === this.dayTargets.length - 1
    if (this.hasRangeLabelTarget) {
      this.rangeLabelTarget.textContent =
        whole ? `Whole trip · ${first} – ${last}` : (first === last ? first : `${first} – ${last}`)
    }
    if (this.hasShownTarget) this.shownTarget.textContent = shown === 1 ? "1 pin" : `${shown} pins`
  }

  // Rows answer to the filter exactly as pins do — the list is a receipt, so it
  // must never show something the map is hiding.
  paintRows(keep) {
    this.rowTargets.forEach((row) => { row.hidden = !keep.has(Number(row.dataset.index)) })
  }

  paintList(shown, nowhere) {
    this.lastShown = shown
    this.lastNowhere = nowhere
    if (!this.hasListTarget) return

    // "In range", not "here": the total counts things the map has nowhere to
    // draw, and calling those "here" would contradict the row that admits them.
    const total = shown + nowhere

    this.element.toggleAttribute("data-list-open", this.listOpen)
    this.listTarget.hidden = !this.listOpen
    if (this.hasListToggleTarget) {
      // Nothing to offer is not an offer. With the filter catching nothing there
      // is no list worth opening, so the chip steps aside rather than promising
      // a panel with a bare header in it.
      this.listToggleTarget.hidden = this.listOpen || total === 0
      this.listToggleTarget.textContent = `Show what's in range · ${total}`
      this.listToggleTarget.setAttribute("aria-expanded", String(this.listOpen))
    }
    if (this.hasListCountTarget) {
      this.listCountTarget.textContent = shown === 1 ? "Showing 1" : `Showing ${shown}`
    }
    if (this.hasNowhereTarget) {
      this.nowhereTarget.hidden = nowhere === 0
      this.nowhereTextTarget.textContent =
        nowhere === 1 ? "1 in range has no location" : `${nowhere} in range have no location`
    }
    // A list the reader opened stays open — but it has to say why it is bare,
    // inside the panel they asked for rather than over the map.
    if (this.hasEmptyRowTarget) this.emptyRowTarget.hidden = total > 0
  }

  // A row is a way back to its pin: centre on it and open its popup, so tapping
  // a name in the list answers "where is that" without a hunt.
  focusRow(event) {
    this.map()?.focusMarker(Number(event.currentTarget.dataset.index))
  }

  map() {
    return this.application.getControllerForElementAndIdentifier(this.canvasTarget, "map")
  }
}
