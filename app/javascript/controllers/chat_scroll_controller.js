import { Controller } from "@hotwired/stimulus"

// Keeps a message list pinned to the newest message. On the scroll container:
//   - scrolls to the bottom when the conversation opens
//   - follows a newly-appended message only if you were already near the bottom
//   - leaves your position alone when older messages are prepended ("load earlier")
export default class extends Controller {
  connect() {
    this.pinned = true
    this.scrollToBottom()
    // Run again after layout settles (e.g. avatars finishing loading).
    requestAnimationFrame(() => this.scrollToBottom())

    this.onScroll = this.onScroll.bind(this)
    this.element.addEventListener("scroll", this.onScroll)

    this.observer = new MutationObserver(this.onMutations.bind(this))
    this.observer.observe(this.element, { childList: true })
  }

  disconnect() {
    this.element.removeEventListener("scroll", this.onScroll)
    this.observer?.disconnect()
  }

  onScroll() {
    const { scrollTop, scrollHeight, clientHeight } = this.element
    this.pinned = scrollHeight - (scrollTop + clientHeight) < 60
  }

  onMutations(mutations) {
    for (const mutation of mutations) {
      for (const node of mutation.addedNodes) {
        // Only follow appends (new messages land as the last child); prepended
        // history is inserted higher up and should not move the viewport.
        if (node.nodeType === 1 && node === this.element.lastElementChild && this.pinned) {
          this.scrollToBottom()
        }
      }
    }
  }

  scrollToBottom() {
    this.element.scrollTop = this.element.scrollHeight
  }
}
