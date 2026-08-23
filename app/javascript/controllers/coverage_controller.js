import { Controller } from "@hotwired/stimulus"

// The coverage strip's two ways into a day (see vacations/_coverage_strip).
//
// * **Peek** — hover or keyboard focus pops the day's row above its column. It
//   is a *clone* of the panel's own row, so the wording is rendered once; the
//   pop is inert and aria-hidden, because each column already carries the same
//   facts in its aria-label.
// * **Select** — a click (or Enter/Space, since the columns are real buttons)
//   opens the day in the panel below and leaves it open. That persistence is
//   the whole point on a phone, where there is no hover and a day with six
//   activities is otherwise unreachable.
//
// Hover deliberately isn't pure CSS: doing it that way would mean a second copy
// of every day's markup, and the pop has to be measured and clamped to stay
// inside the card anyway.
export default class extends Controller {
  static targets = ["day", "detail", "panel", "pop"]

  connect() {
    this.selected = null
    this.showToday()
  }

  // A long trip's strip scrolls, and its left edge is the *start* of the trip —
  // which is the least useful place to be while the trip is running. Open on
  // today when there is one, so "where are we" needs no scrolling at all.
  showToday() {
    const today = this.dayTargets.find((day) => day.hasAttribute("data-today"))
    if (today) this.#reveal(today, { centre: true })
  }

  // Nudges the strip just enough to bring a column into view. Only ever touches
  // the strip's own scroll — never scrollIntoView, which would drag the page.
  #reveal(cell, { centre = false } = {}) {
    const track = cell.parentElement
    if (!track || track.scrollWidth <= track.clientWidth) return

    const left = cell.offsetLeft - track.offsetLeft
    if (centre) {
      track.scrollLeft = left - (track.clientWidth - cell.offsetWidth) / 2
      return
    }
    const right = left + cell.offsetWidth
    if (left < track.scrollLeft) track.scrollLeft = left - 8
    else if (right > track.scrollLeft + track.clientWidth) track.scrollLeft = right - track.clientWidth + 8
  }

  // Clicking the open day again closes it — the panel's close button is the
  // obvious control, but tapping the same column back off is the reflex.
  select(event) {
    const day = event.currentTarget.dataset.day
    if (day === this.selected) {
      this.clear()
      return
    }

    this.selected = day
    this.unpeek() // the panel below is about to say this; don't say it twice
    this.dayTargets.forEach((button) => {
      button.setAttribute("aria-pressed", String(button.dataset.day === day))
    })
    this.detailTargets.forEach((detail) => {
      detail.hidden = detail.dataset.day !== day
    })
    this.panelTarget.hidden = false
  }

  // Called from the close button (hand focus back) and internally (don't).
  close() {
    this.clear({ restoreFocus: true })
  }

  clear({ restoreFocus = false } = {}) {
    const previous = this.selected
    this.selected = null
    this.dayTargets.forEach((button) => button.setAttribute("aria-pressed", "false"))
    this.detailTargets.forEach((detail) => { detail.hidden = true })
    this.panelTarget.hidden = true
    // The close button lives inside what we just hid, so without this the
    // keyboard is dumped at the top of the document.
    if (restoreFocus && previous) {
      this.dayTargets.find((button) => button.dataset.day === previous)?.focus()
    }
  }

  peek(event) {
    const button = event.currentTarget
    // The selected day already has its panel open below the strip; popping the
    // same content over it too is two copies of one answer.
    if (button.dataset.day === this.selected) return

    const detail = this.detailTargets.find((node) => node.dataset.day === button.dataset.day)
    if (!detail) return

    const copy = detail.cloneNode(true)
    copy.hidden = false
    this.popTarget.replaceChildren(copy)
    this.popTarget.hidden = false
    this.#place(button)
  }

  // Arrow keys walk the strip, moving the single tab stop with the focus. Sixty
  // columns would otherwise be sixty tab stops — twice over, since the page
  // renders the strip on Home and on Events.
  walk(event) {
    const keys = { ArrowLeft: -1, ArrowRight: 1, Home: "first", End: "last" }
    const move = keys[event.key]
    if (move === undefined) return

    const days = this.dayTargets
    const from = days.indexOf(event.target)
    if (from < 0) return

    let to
    if (move === "first") to = 0
    else if (move === "last") to = days.length - 1
    else to = Math.min(days.length - 1, Math.max(0, from + move))

    event.preventDefault()
    days.forEach((button, i) => { button.tabIndex = i === to ? 0 : -1 })
    days[to].focus()
    // Focus alone doesn't scroll a column into view once the strip overflows, so
    // walking off the edge would move the keyboard somewhere invisible.
    this.#reveal(days[to])
  }

  unpeek() {
    this.popTarget.hidden = true
    this.popTarget.replaceChildren()
  }

  // Centre the pop on its column, then clamp it into the strip's width so a day
  // at either end doesn't hang off the card.
  #place(button) {
    const wrap = this.popTarget.parentElement.getBoundingClientRect()
    const column = button.getBoundingClientRect()
    const width = this.popTarget.offsetWidth
    const centre = column.left + column.width / 2 - wrap.left
    const limit = Math.max(0, wrap.width - width)

    this.popTarget.style.left = `${Math.max(0, Math.min(centre - width / 2, limit))}px`

    // Vertical room has to be measured too, not just horizontal: above the
    // column is the default, but the strip often sits near the top of the
    // viewport and the pop would be cut off by it.
    const above = column.top
    const needed = this.popTarget.offsetHeight + 8
    const flip = above < needed && window.innerHeight - column.bottom > above
    this.popTarget.toggleAttribute("data-flip", flip)
    if (flip) this.popTarget.setAttribute("data-flip", "below")
  }
}
