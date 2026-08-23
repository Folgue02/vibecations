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
  static targets = ["canvas", "type", "count", "day", "rangeLabel", "shown", "reset",
                    "veil", "empty", "emptyTitle", "emptyBody"]
  static values = { groups: Array }

  connect() {
    this.markers = JSON.parse(this.canvasTarget.dataset.mapMarkersValue || "[]")
    this.off = new Set()
    this.from = 0
    this.to = Math.max(this.dayTargets.length - 1, 0)
    this.refresh()
    this.revealStart()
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
    // Picking a range takes two taps, and the first one lands on a single day
    // that is often empty. Announcing "nothing in this range" between the taps
    // reads as a refusal — it tells you that you can't do the thing you are
    // halfway through doing. So the empty card waits to see if you're finished.
    this.refresh({ settle: true })
  }

  showWholeTrip() {
    this.from = 0
    this.to = Math.max(this.dayTargets.length - 1, 0)
    this.refresh()
    this.revealStart()
  }

  // The empty card's escape hatch: widen the days *and* bring every type back,
  // since either could be what emptied the map.
  showEverything() {
    this.off.clear()
    this.showWholeTrip()
  }

  // How long a half-made range is left alone before the empty card speaks up.
  static SETTLE_MS = 1400

  refresh({ settle = false } = {}) {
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

    this.map()?.showOnly(keep)
    this.paintTypes(counts)
    this.paintDays()
    this.paintSummary(keep.size)

    clearTimeout(this.settleTimer)
    // An empty result is hidden the instant it stops being true, always — only
    // *announcing* one is ever delayed.
    if (keep.size > 0 || !settle) this.paintEmpty(keep.size)
    else {
      this.paintEmpty(-1)
      this.settleTimer = setTimeout(() => this.paintEmpty(0), this.constructor.SETTLE_MS)
    }
  }

  disconnect() {
    clearTimeout(this.settleTimer)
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
    if (this.hasResetTarget) this.resetTarget.hidden = whole
  }

  // `shown` of -1 means "empty, but hold your tongue" — see #refresh.
  paintEmpty(shown) {
    if (!this.hasEmptyTarget) return

    // A trip with nothing pinned at all keeps its own copy, rendered server-side;
    // only the filtered-to-nothing case is written here.
    const filterable = this.markers.length > 0
    const show = shown === 0
    this.emptyTarget.hidden = !show
    if (this.hasVeilTarget) this.veilTarget.hidden = !show
    if (!show || !filterable || !this.hasEmptyTitleTarget) return

    this.emptyTitleTarget.textContent = "Nothing in this range"
    this.emptyBodyTarget.textContent = this.off.size
      ? "Nothing shown overlaps these days — and the types you've turned off aren't counted either."
      : "No place, activity, stay or travel overlaps the days you've selected."
  }

  map() {
    return this.application.getControllerForElementAndIdentifier(this.canvasTarget, "map")
  }
}
