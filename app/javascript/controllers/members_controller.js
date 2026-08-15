import { Controller } from "@hotwired/stimulus"

// Folds the trip page's members rail away on desktop by flipping data-members on
// the page grid; CSS animates the grid column to zero width. The choice sticks
// per browser so it survives navigation.
const KEY = "vibecations:members-rail"

export default class extends Controller {
  connect() {
    if (localStorage.getItem(KEY) === "closed") this.element.dataset.members = "closed"
  }

  toggle() {
    const closed = this.element.dataset.members !== "closed"
    this.element.dataset.members = closed ? "closed" : "open"
    localStorage.setItem(KEY, closed ? "closed" : "open")
  }
}
