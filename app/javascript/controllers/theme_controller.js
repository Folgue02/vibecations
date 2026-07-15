import { Controller } from "@hotwired/stimulus"

// Toggles light/dark mode by flipping the `dark` class on <html> and persisting
// the choice to localStorage. The initial class is set by the no-flash script
// in the layout head so there's no wrong-theme flicker on load.
export default class extends Controller {
  toggle() {
    const isDark = document.documentElement.classList.toggle("dark")
    localStorage.setItem("theme", isDark ? "dark" : "light")
  }
}
