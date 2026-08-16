import { Controller } from "@hotwired/stimulus"

// The detail sheet's photo viewer. The sheet is itself a <dialog>, so it must
// never open a lightbox dialog on top (see lightbox_controller, which does that
// for the full page). Instead this swaps the sheet's *body*: tapping a thumbnail
// hides the detail pane and reveals a photo pane with ‹ ›, a position indicator
// and a Back button — plus the shared modal header's [data-sheet-back] affordance,
// which lives outside this controller's element so it is wired up by hand.
//
// While the pane is up the dialog carries [data-sheet-pane="photo"], which CSS
// uses to hide the sheet's action footer: Edit / Remove belong to the item, not
// to the photo. One attribute on an element this controller already holds is
// less fragile than reaching for a second node by selector.
//
// Photo sources come straight from the thumbnails (they already point at the
// full-size blob), exactly as the lightbox does.
export default class extends Controller {
  static targets = ["detail", "pane", "image", "thumb", "position"]

  connect() {
    this.dialog = this.element.closest("dialog")
    this.headerBack = this.dialog?.querySelector("[data-sheet-back]")
    this.headerBack?.addEventListener("click", this.onHeaderBack)
    document.addEventListener("keydown", this.onKey)
  }

  disconnect() {
    this.headerBack?.removeEventListener("click", this.onHeaderBack)
    document.removeEventListener("keydown", this.onKey)
    this.revealHeaderBack(false)
    this.showPane(false)
  }

  onHeaderBack = () => this.back()

  get inPane() {
    return this.hasPaneTarget && !this.paneTarget.hidden
  }

  open(event) {
    this.index = Number(event.currentTarget.dataset.index || 0)
    this.detailTarget.hidden = true
    this.paneTarget.hidden = false
    this.revealHeaderBack(true)
    this.showPane(true)
    this.render()
    this.scrollBodyTop()
  }

  back() {
    if (!this.inPane) return
    this.paneTarget.hidden = true
    this.detailTarget.hidden = false
    this.revealHeaderBack(false)
    this.showPane(false)
    this.scrollBodyTop()
  }

  prev() {
    this.index = (this.index - 1 + this.thumbTargets.length) % this.thumbTargets.length
    this.render()
  }

  next() {
    this.index = (this.index + 1) % this.thumbTargets.length
    this.render()
  }

  render() {
    this.imageTarget.src = this.thumbTargets[this.index].src
    this.imageTarget.dataset.index = this.index
    this.positionTarget.textContent = `${this.index + 1}/${this.thumbTargets.length}`
  }

  revealHeaderBack(on) {
    if (this.headerBack) this.headerBack.hidden = !on
  }

  // Drives .form-modal[data-sheet-pane="photo"] .form-sheet-foot { display: none }.
  showPane(on) {
    if (!this.dialog) return
    if (on) this.dialog.dataset.sheetPane = "photo"
    else delete this.dialog.dataset.sheetPane
  }

  scrollBodyTop() {
    this.dialog?.querySelector(".form-sheet-body")?.scrollTo(0, 0)
  }

  // ← / → page through; Esc steps back to the detail rather than closing the
  // whole sheet. preventDefault stops the dialog's native close request.
  onKey = (event) => {
    if (!this.inPane) return
    if (event.key === "ArrowLeft") this.prev()
    else if (event.key === "ArrowRight") this.next()
    else if (event.key === "Escape") {
      event.preventDefault()
      event.stopPropagation()
      this.back()
    }
  }
}
