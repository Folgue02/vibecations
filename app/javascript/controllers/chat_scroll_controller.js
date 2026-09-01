import { Controller } from "@hotwired/stimulus"

// Keeps a message list pinned to the newest message, and marks the conversation
// read as messages arrive while you're actually looking at it.
//   - scrolls to the bottom on open
//   - follows a newly-appended message only if you were already near the bottom
//   - leaves your position alone when older messages are prepended ("load earlier")
//   - pings the read endpoint (debounced) when a message arrives while you're at
//     the bottom and the tab is visible, and when you refocus a tab at the bottom
export default class extends Controller {
  static values = { readUrl: String }

  connect() {
    this.pinned = true
    this.pinToBottom()

    this.onScroll = this.onScroll.bind(this)
    this.onVisibility = this.onVisibility.bind(this)
    this.element.addEventListener("scroll", this.onScroll)
    document.addEventListener("visibilitychange", this.onVisibility)

    this.observer = new MutationObserver(this.onMutations.bind(this))
    this.observer.observe(this.element, { childList: true })
  }

  disconnect() {
    this.element.removeEventListener("scroll", this.onScroll)
    document.removeEventListener("visibilitychange", this.onVisibility)
    this.observer?.disconnect()
    cancelAnimationFrame(this.pinFrame)
    clearTimeout(this.readTimer)
  }

  onScroll() {
    if (this.pinning) return // our own scroll, mid-pin — not the reader moving

    const { scrollTop, scrollHeight, clientHeight } = this.element
    this.pinned = scrollHeight - (scrollTop + clientHeight) < 60
  }

  onVisibility() {
    if (document.visibilityState === "visible" && this.pinned) this.scheduleMarkRead()
  }

  onMutations(mutations) {
    for (const mutation of mutations) {
      for (const node of mutation.addedNodes) {
        // Only follow appends (new messages land as the last child); prepended
        // history is inserted higher up and should not move the viewport.
        if (node.nodeType === 1 && node === this.element.lastElementChild && this.pinned) {
          this.pinToBottom()
          if (document.visibilityState === "visible") this.scheduleMarkRead()
        }
      }
    }
  }

  // Collapse a burst of arrivals into a single read ping.
  scheduleMarkRead() {
    if (!this.hasReadUrlValue) return

    clearTimeout(this.readTimer)
    this.readTimer = setTimeout(() => this.markRead(), 400)
  }

  // The reply carries this reader's corrected unread badges (see ChatBadges), so
  // the count for the conversation they are looking at clears itself instead of
  // waiting for whatever happens next.
  markRead() {
    const token = document.querySelector('meta[name="csrf-token"]')?.content
    fetch(this.readUrlValue, {
      method: "POST",
      headers: { "X-CSRF-Token": token || "", Accept: "text/vnd.turbo-stream.html" },
      keepalive: true
    }).then((response) => {
      if (response.ok && response.headers.get("content-type")?.includes("turbo-stream")) {
        response.text().then((html) => window.Turbo.renderStreamMessage(html))
      }
    })
  }

  // The contract: once a tick's mutations have all landed, the list is at the
  // bottom. We pin immediately so an arriving message is never visibly late,
  // then again on the next animation frame — which runs after every observer
  // callback for that tick (message-group inserting a day divider, own-message
  // flipping a row) and after layout. Pinning only once loses the race whenever
  // something else grows the list in the same tick, and observer callback order
  // is not ours to decide.
  //
  // The re-pin still asks whether the reader wants to be at the bottom, so
  // scrolling away is never overridden. That is what makes `pinning`
  // load-bearing rather than decoration: the scroll event from the *first* pin
  // is delivered after the divider has landed, so it would measure a 65px gap,
  // conclude the reader had scrolled away, and cancel the very re-pin meant to
  // close that gap. Suppressing onScroll for the frame keeps `pinned` meaning
  // "the reader is following along" instead of "our own scroll landed short".
  pinToBottom() {
    this.pinning = true
    this.scrollToBottom()
    cancelAnimationFrame(this.pinFrame)
    this.pinFrame = requestAnimationFrame(() => {
      this.pinning = false
      if (this.pinned) this.scrollToBottom()
    })
  }

  scrollToBottom() {
    this.element.scrollTop = this.element.scrollHeight
  }
}
