import { Controller } from "@hotwired/stimulus"

// Applies a theme the moment its option is chosen and immediately persists the
// choice — no separate "Save" step. The [data-theme] token lives on <body> so
// the swap is instant (and cross-fades via the View Transitions API); the form
// is then submitted in the background to save it. The server responds 204, so
// there's no page re-render or flash.
export default class extends Controller {
  choose(event) {
    const theme = event.target.value
    const apply = () => {
      // Both: <body> drives the visible theme (Turbo re-renders it each visit);
      // <html> drives the root background and color-scheme (native controls,
      // scrollbars, no-flash canvas).
      document.documentElement.dataset.theme = theme
      document.body.dataset.theme = theme
    }

    if (document.startViewTransition) {
      document.startViewTransition(apply)
    } else {
      apply()
    }

    this.element.requestSubmit()
  }
}
