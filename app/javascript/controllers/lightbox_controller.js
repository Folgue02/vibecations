import { Controller } from "@hotwired/stimulus"

// A simple in-page image lightbox: clicking a thumbnail opens a modal showing
// the full picture, with prev/next arrows (and ← / → keys) to page through the
// set. The thumbnails already point at the full-size blob, so we just reuse
// their src — no separate large URL needed.
export default class extends Controller {
  static targets = ["dialog", "image", "thumb"]

  open(event) {
    this.index = this.thumbTargets.indexOf(event.currentTarget)
    this.show()
    this.dialogTarget.showModal()
  }

  show() {
    this.imageTarget.src = this.thumbTargets[this.index].src
    this.imageTarget.dataset.index = this.index
  }

  prev() {
    this.index = (this.index - 1 + this.thumbTargets.length) % this.thumbTargets.length
    this.show()
  }

  next() {
    this.index = (this.index + 1) % this.thumbTargets.length
    this.show()
  }

  close() {
    this.dialogTarget.close()
  }

  // Close when the click lands on the backdrop rather than the image/arrows.
  backdrop(event) {
    if (event.target === this.dialogTarget) this.close()
  }

  key(event) {
    if (event.key === "ArrowLeft") this.prev()
    else if (event.key === "ArrowRight") this.next()
  }
}
