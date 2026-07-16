import { Controller } from "@hotwired/stimulus"

// Live-previews a theme on the settings page by swapping the [data-theme] token
// on <html> as the user picks a radio option. The choice isn't saved until the
// form is submitted (which reloads with the persisted theme).
export default class extends Controller {
  preview(event) {
    document.documentElement.dataset.theme = event.target.value
  }
}
