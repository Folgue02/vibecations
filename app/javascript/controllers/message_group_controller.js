import { Controller } from "@hotwired/stimulus"

// Groups the chat list: consecutive messages from one sender read as a single
// block — one avatar, one name, tight spacing, squared inner corners — with a
// day divider above the first message and at every calendar-day change.
//
// This has to happen in the browser. A message is rendered once and broadcast to
// every participant (outside any request), so the server never knows what the
// reader already has above the new row, and rows arrive one at a time. Appending
// a message therefore only ever *changes classes* on the row above it; nothing in
// the list is re-rendered. Prepending a page of history ("load earlier") runs the
// exact same pass.
//
// Grouping deliberately never asks which side a row is on: .is-own is a mirror
// applied by own_message, so depending on it would create an ordering race.
export default class extends Controller {
  // today: the server's calendar day, so the wording never depends on the
  // reader's clock (see relativeLabel).
  static values = { today: String }

  connect() {
    this.onClick = this.onClick.bind(this)
    this.element.addEventListener("click", this.onClick)
    this.observer = new MutationObserver(() => this.regroup())
    this.regroup()
    this.observer.observe(this.element, { childList: true })
  }

  disconnect() {
    this.element.removeEventListener("click", this.onClick)
    this.observer?.disconnect()
  }

  // Touch has no hover, so tapping a bubble is how you ask for its time. One
  // message at a time; taps on a mention are left to the link.
  onClick(event) {
    // The time counts as part of the target: on touch it is the thing your tap
    // just asked for, so it has to be able to dismiss itself too.
    const hit = event.target.closest(".bubble, .msg-time")
    if (!hit || event.target.closest("a")) return

    const row = hit.closest(".msg")
    const wasRevealed = row.classList.contains("is-revealed")
    this.revealed?.classList.remove("is-revealed")
    this.revealed = null
    if (wasRevealed) return

    row.classList.add("is-revealed")
    this.revealed = row
  }

  regroup() {
    // Rebuilding the dividers is itself a childList mutation — don't re-enter.
    this.observer.disconnect()
    try {
      const rows = Array.from(this.element.children).filter((el) => el.matches(".msg, .system-row"))
      this.rebuildDividers(rows)
      this.applyGrouping(rows)
    } finally {
      this.observer.observe(this.element, { childList: true })
    }
  }

  // Thrown away and rebuilt on every pass, so repeated recomputes (a broadcast,
  // a prepended page, a Turbo restore) can never stack duplicates — and so a
  // label that has gone stale (see relativeLabel) is re-derived.
  //
  // The *first* row always gets one too. Every message on screen then sits under
  // a date, and it makes the alternative impossible: with dividers only at
  // changes, the oldest visible message has none until "load earlier" reveals a
  // still-older day, at which point a divider appears retroactively above a
  // message that has been sitting there unlabelled.
  rebuildDividers(rows) {
    this.element.querySelectorAll(".chat-day").forEach((el) => el.remove())

    rows.forEach((row, i) => {
      const above = rows[i - 1]
      if (above && above.dataset.msgDay === row.dataset.msgDay) return
      row.before(this.divider(row.dataset.msgDay, row.dataset.msgDayLabel))
    })
  }

  divider(key, label) {
    const el = document.createElement("div")
    const span = document.createElement("span")
    el.className = "chat-day"
    span.textContent = this.relativeLabel(key) || label || ""
    el.append(span)
    return el
  }

  // The server stamps the day *key* (absolute, in the app's zone) and an
  // absolute *label* — never a relative one, because HTML rendered before
  // midnight would still say "Today" the next morning, and "load earlier" would
  // then insert a divider labelled "Today" above what is now yesterday.
  //
  // The wording is the only part that depends on "now" — and "now" is the
  // *server's*, handed over as todayValue. Asking the browser was wrong: the app
  // runs in UTC and a reader in any other zone straddles midnight for part of
  // every day, so a message posted today rendered as "Yesterday" (and the suite
  // failed for two hours a night). The client compares two strings and derives
  // no date of its own.
  relativeLabel(key) {
    if (!key || !this.hasTodayValue) return null
    if (key === this.todayValue) return "Today"
    if (key === this.dayBefore(this.todayValue)) return "Yesterday"

    return null
  }

  // The calendar day before an ISO date, without going through the local zone:
  // `new Date("2026-08-22")` is UTC midnight, so reading it back with local
  // getters can land on the wrong day.
  dayBefore(key) {
    const date = new Date(`${key}T00:00:00Z`)
    date.setUTCDate(date.getUTCDate() - 1)
    return date.toISOString().slice(0, 10)
  }

  applyGrouping(rows) {
    rows.forEach((row, i) => {
      if (!row.classList.contains("msg")) return
      row.classList.toggle("is-first", !this.joins(rows[i - 1], row))
      row.classList.toggle("is-last", !this.joins(row, rows[i + 1]))
    })
  }

  // Two rows belong to the same block when both are a person's message, from the
  // same person, on the same day. A system line or a day change breaks the block
  // on both sides — so alternating single messages stay first *and* last, and keep
  // their full corners, their avatar and the full gap between blocks.
  joins(above, below) {
    if (!above || !below) return false
    if (!above.classList.contains("msg") || !below.classList.contains("msg")) return false

    return above.dataset.msgSender === below.dataset.msgSender &&
      above.dataset.msgDay === below.dataset.msgDay
  }
}
