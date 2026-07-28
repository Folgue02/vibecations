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
    this.scrollToBottom()
    requestAnimationFrame(() => this.scrollToBottom()) // after layout settles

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
    clearTimeout(this.readTimer)
  }

  onScroll() {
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
          this.scrollToBottom()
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

  markRead() {
    const token = document.querySelector('meta[name="csrf-token"]')?.content
    fetch(this.readUrlValue, {
      method: "POST",
      headers: { "X-CSRF-Token": token || "" },
      keepalive: true
    })
  }

  scrollToBottom() {
    this.element.scrollTop = this.element.scrollHeight
  }
}
