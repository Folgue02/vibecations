import { Controller } from "@hotwired/stimulus"

// Live-previews a theme on the settings page by swapping the [data-theme] token
// on <body> as the user picks a radio option. The token lives on <body> (not
// <html>) so Turbo Drive re-renders it on every visit: an unsaved preview is
// discarded on navigation, and a saved theme applies immediately after the
// redirect. The choice isn't persisted until the form is submitted.
//
// The swap is wrapped in a View Transition so the whole page (gradient
// background included) cross-fades between themes instead of snapping. CSS
// gradients can't be animated with `transition`, so this is the clean way to
// soften the change; browsers without the API just apply it instantly.
export default class extends Controller {
  preview(event) {
    const theme = event.target.value
    const apply = () => { document.body.dataset.theme = theme }

    if (document.startViewTransition) {
      document.startViewTransition(apply)
    } else {
      apply()
    }
  }
}
