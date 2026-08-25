import { Controller } from "@hotwired/stimulus"

// The emoji field. Three ways in, because none of them reaches everybody:
//
//   * eighteen quick picks, for the common case;
//   * "All emoji" — a searchable grid of all 1914, because **there is no web API
//     to open the OS emoji panel on a desktop**. `showPicker()` covers date, time,
//     colour and select; emoji is not on that list, so the picker has to be ours;
//   * the field itself, which on a phone opens the keyboard's own emoji key, and
//     anywhere accepts a paste.
//
// The list is fetched once on first open and cached on the class — 51KB is not
// worth carrying on every form that happens to contain an emoji field, and a
// second field on the page should not fetch it again.
export default class extends Controller {
  static targets = [ "input", "option", "more", "panel", "search", "grid", "empty" ]
  static values = { source: String }

  // Shared across every instance and every form: the data never changes.
  static cached = null

  connect() {
    this.highlight(this.inputTarget.value)
  }

  // Tapping the emoji that is already chosen clears it, which is the reflex.
  select(event) {
    const value = event.currentTarget.dataset.emoji
    this.commit(this.inputTarget.value === value ? "" : value)
  }

  // From the grid: picking is a decision, so it closes.
  pick(event) {
    this.commit(event.currentTarget.dataset.emoji)
    this.close()
  }

  commit(value) {
    this.inputTarget.value = value
    this.highlight(value)
  }

  sync() {
    this.highlight(this.inputTarget.value)
  }

  highlight(value) {
    this.optionTargets.forEach((option) => {
      option.classList.toggle("emoji-active", option.dataset.emoji === value && value !== "")
    })
  }

  // ---- All emoji ----------------------------------------------------------

  toggle() {
    this.panelTarget.hidden ? this.open() : this.close()
  }

  async open() {
    this.panelTarget.hidden = false
    this.moreTarget.setAttribute("aria-expanded", "true")
    // On a phone the panel takes the sheet over, so the form behind must not
    // scroll away underneath it.
    document.documentElement.classList.add("picking-an-emoji")
    await this.render()
    this.searchTarget.focus()
  }

  close() {
    this.panelTarget.hidden = true
    this.moreTarget.setAttribute("aria-expanded", "false")
    document.documentElement.classList.remove("picking-an-emoji")
  }

  load() {
    const Klass = this.constructor
    // The in-flight promise is cached, not just the result, so two fields opening
    // at once make one request rather than two.
    Klass.cached ||= fetch(this.sourceValue, { headers: { Accept: "application/json" } })
      .then((response) => (response.ok ? response.json() : []))
      .catch(() => [])
    return Klass.cached
  }

  async render() {
    const groups = await this.load()
    const query = this.searchTarget.value.trim().toLowerCase()
    const grid = this.gridTarget
    grid.replaceChildren()

    let shown = 0
    for (const group of groups) {
      const matches = query
        ? group.emoji.filter(([ , name ]) => name.includes(query))
        : group.emoji
      if (!matches.length) continue

      // The group heading is skipped while searching: with results scattered
      // across nine groups, the headings are more furniture than signal.
      if (!query) {
        const heading = document.createElement("p")
        heading.className = "emoji-group"
        heading.textContent = group.group
        grid.appendChild(heading)
      }

      const row = document.createElement("div")
      row.className = "emoji-row"
      for (const [ emoji, name ] of matches) {
        const button = document.createElement("button")
        button.type = "button"
        button.className = "emoji-option"
        button.dataset.emoji = emoji
        button.title = name
        button.setAttribute("aria-label", name)
        button.textContent = emoji
        button.addEventListener("click", (event) => this.pick(event))
        row.appendChild(button)
        shown += 1
      }
      grid.appendChild(row)
    }

    this.emptyTarget.hidden = shown > 0
  }

  search() {
    clearTimeout(this.searchTimer)
    // Rebuilding ~1900 buttons on every keystroke is the one thing that would
    // make this feel slow.
    this.searchTimer = setTimeout(() => this.render(), 120)
  }
}
