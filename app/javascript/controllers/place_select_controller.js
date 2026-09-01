import { Controller } from "@hotwired/stimulus"

// The "Part of a place" listbox: a field that unfolds into the trip's places,
// each with its emoji, name and dates. A native <select> can show none of that,
// which is the whole reason this exists.
//
// The value lives in a hidden input, and the chosen row's scheduling bounds are
// copied onto it as data attributes — that input is what `event_form` reads to
// clamp the activity's date and time to the place. Selecting dispatches
// `place-select:change` from it, so the form re-clamps without knowing anything
// about this controller.
//
// Focus stays on the button the whole time (aria-activedescendant), so there is
// no roving tabindex to keep in step with a list that scrolls inside itself.
export default class extends Controller {
  static targets = [ "input", "button", "list", "option", "tile", "name", "when" ]

  connect() {
    this.onDocumentClick = this.onDocumentClick.bind(this)
    this.focusedIndex = this.selectedIndex()
  }

  disconnect() {
    document.removeEventListener("click", this.onDocumentClick)
  }

  toggle() {
    this.listTarget.hidden ? this.open() : this.close()
  }

  open() {
    this.listTarget.hidden = false
    this.element.classList.add("is-open")
    this.buttonTarget.setAttribute("aria-expanded", "true")
    this.focus(this.selectedIndex())
    document.addEventListener("click", this.onDocumentClick)
  }

  close({ refocus = false } = {}) {
    this.listTarget.hidden = true
    this.element.classList.remove("is-open")
    this.buttonTarget.setAttribute("aria-expanded", "false")
    this.buttonTarget.removeAttribute("aria-activedescendant")
    document.removeEventListener("click", this.onDocumentClick)
    if (refocus) this.buttonTarget.focus()
  }

  // Clicking a row.
  choose(event) {
    this.apply(event.currentTarget)
    this.close({ refocus: true })
  }

  keydown(event) {
    const closed = this.listTarget.hidden

    if (closed) {
      if ([ "ArrowDown", "ArrowUp", "Enter", " " ].includes(event.key)) {
        event.preventDefault()
        this.open()
      }
      return
    }

    switch (event.key) {
      case "ArrowDown": this.move(1); break
      case "ArrowUp": this.move(-1); break
      case "Home": this.focus(0); break
      case "End": this.focus(this.optionTargets.length - 1); break
      case "Enter":
      case " ":
        this.apply(this.optionTargets[this.focusedIndex])
        this.close({ refocus: true })
        break
      case "Escape":
        this.close({ refocus: true })
        break
      case "Tab":
        this.close()
        return
      default:
        return
    }
    event.preventDefault()
  }

  move(step) {
    const last = this.optionTargets.length - 1
    this.focus(Math.min(last, Math.max(0, this.focusedIndex + step)))
  }

  focus(index) {
    this.focusedIndex = index
    this.optionTargets.forEach((option, i) => {
      if (i === index) option.setAttribute("data-focused", "")
      else option.removeAttribute("data-focused")
    })

    const option = this.optionTargets[index]
    if (!option) return
    this.buttonTarget.setAttribute("aria-activedescendant", option.id)
    // The list scrolls inside itself, so a row reached by keyboard has to be
    // brought into view by hand — `focus()` never happens on it.
    option.scrollIntoView({ block: "nearest" })
  }

  // Copies a row's identity and its scheduling window onto the field and the
  // hidden input, then tells the form.
  apply(option) {
    if (!option) return

    const { value, emoji, name, when, start, end, startTime, endTime } = option.dataset

    this.inputTarget.value = value || ""
    setData(this.inputTarget, "start", start)
    setData(this.inputTarget, "end", end)
    setData(this.inputTarget, "startTime", startTime)
    setData(this.inputTarget, "endTime", endTime)

    this.tileTarget.textContent = emoji || ""
    this.tileTarget.hidden = !emoji
    this.nameTarget.textContent = name
    this.whenTarget.textContent = when || ""
    this.whenTarget.hidden = !when

    this.optionTargets.forEach((row) => {
      row.setAttribute("aria-selected", row === option ? "true" : "false")
    })

    this.inputTarget.dispatchEvent(new CustomEvent("place-select:change", { bubbles: true }))
  }

  selectedIndex() {
    const index = this.optionTargets.findIndex((o) => o.getAttribute("aria-selected") === "true")
    return index === -1 ? 0 : index
  }

  onDocumentClick(event) {
    if (!this.element.contains(event.target)) this.close()
  }
}

// A bound that no longer applies has to be *removed*, not blanked: a stale one
// left on the element silently refuses every value (see UI_PATTERNS).
function setData(element, key, value) {
  if (value) element.dataset[key] = value
  else delete element.dataset[key]
}
