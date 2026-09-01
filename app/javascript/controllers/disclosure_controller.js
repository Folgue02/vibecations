import { Controller } from "@hotwired/stimulus"

// A simple expand/collapse for a collapsible section (a place card, or a day
// dropdown in the timeline): the toggle shows/hides the body and rotates the
// chevron. Starts expanded. expand()/collapse() are public so a group controller
// can drive many at once (see disclosure-group).
export default class extends Controller {
  static targets = ["body", "chevron"]

  // The server renders the closed state with `hidden`; mirror it into data-open
  // so the CSS has something to transition from and toggle() has one source of
  // truth while a collapse is still animating.
  connect() {
    this.open = !this.bodyTarget.hidden
    this.bodyTarget.dataset.open = String(this.open)
    // Whether this section is collapsed is the reader's decision, and it lives
    // only in the DOM — which a morph rewrites from a server that has no idea.
    // Without this, someone else adding an activity re-opens every section you
    // closed. (See UI_PATTERNS: a controller that owns DOM state must re-assert
    // it after a morph.)
    this.onMorph = () => this.#set(this.open, false)
    document.addEventListener("turbo:morph", this.onMorph)
  }

  disconnect() {
    document.removeEventListener("turbo:morph", this.onMorph)
  }

  toggle() {
    this.bodyTarget.dataset.open === "false" ? this.expand() : this.collapse()
  }

  // animate: false is for a caller changing many at once (see disclosure-group).
  expand({ animate = true } = {}) {
    this.#set(true, animate)
  }

  collapse({ animate = true } = {}) {
    this.#set(false, animate)
  }

  // Chevron points down when expanded (rotate-90), right when collapsed.
  //
  // `hidden` and the height animation can't run at the same time — `hidden` is
  // display:none, which has no height to transition — so they take turns:
  // opening un-hides first and animates on the next frame; closing animates
  // first and hides when the transition ends, which is what keeps collapsed
  // content out of the accessibility tree and off the tab order.
  #set(open, animate = true) {
    this.open = open
    const body = this.bodyTarget
    const still = !animate || window.matchMedia("(prefers-reduced-motion: reduce)").matches

    // Belt and braces for the instant path: `hidden` alone usually prevents a
    // transition, but not in every order of operations, and a bulk expand that
    // animates anyway is what made the suite flaky.
    if (still) {
      body.dataset.instant = ""
      requestAnimationFrame(() => delete body.dataset.instant)
    }

    if (open) {
      body.hidden = false
      if (still) {
        body.dataset.open = "true"
      } else {
        // Force the browser to compute the collapsed state *now*, before asking
        // it to grow. A requestAnimationFrame is not enough: un-hiding and
        // setting data-open can land in the same style recalculation, and with
        // no 0fr starting value there is nothing to transition from — the panel
        // just appears while collapsing still animates. Reading a layout
        // property is what makes the starting value real.
        void body.offsetHeight
        body.dataset.open = "true"
      }
    } else {
      body.dataset.open = "false"
      // No transition to wait for when it isn't animating — hide it now, or it
      // never gets hidden at all.
      if (still) body.hidden = true
      else body.addEventListener("transitionend", this.#hideIfClosed, { once: true })
    }

    if (this.hasChevronTarget) this.chevronTarget.classList.toggle("rotate-90", open)
    this.element.setAttribute("aria-expanded", String(open))
  }

  #hideIfClosed = (event) => {
    if (event.propertyName !== "grid-template-rows") return
    if (this.bodyTarget.dataset.open === "false") this.bodyTarget.hidden = true
  }
}
