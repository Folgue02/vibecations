import { Controller } from "@hotwired/stimulus"

// A small dropdown menu. Put the controller on a relatively-positioned wrapper
// that holds a trigger button (data-action="menu#toggle") and the panel
// (data-menu-target="panel"). Closes on outside click or Escape.
export default class extends Controller {
  static targets = ["panel"]

  connect() {
    this.onDocumentClick = this.onDocumentClick.bind(this)
    this.onKeydown = this.onKeydown.bind(this)
  }

  disconnect() {
    this.removeListeners()
  }

  toggle(event) {
    event.preventDefault()
    this.panelTarget.hidden ? this.open() : this.close()
  }

  open() {
    this.panelTarget.hidden = false
    document.addEventListener("click", this.onDocumentClick)
    document.addEventListener("keydown", this.onKeydown)
  }

  close() {
    this.panelTarget.hidden = true
    this.removeListeners()
  }

  removeListeners() {
    document.removeEventListener("click", this.onDocumentClick)
    document.removeEventListener("keydown", this.onKeydown)
  }

  onDocumentClick(event) {
    if (!this.element.contains(event.target)) this.close()
  }

  onKeydown(event) {
    if (event.key === "Escape") this.close()
  }
}
