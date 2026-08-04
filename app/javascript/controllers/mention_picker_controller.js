import { Controller } from "@hotwired/stimulus"

// Inline autocomplete for the chat composer: type a sigil (@ for people; # / $
// for events / stays) and pick from a dropdown. Candidates are embedded in the
// page (no network). Selecting inserts the plain "@Name" text the server already
// resolves to a reference. Put this on a relatively-positioned wrapper that holds
// the <textarea> (target "input") and the dropdown <ul> (target "menu").
export default class extends Controller {
  static targets = ["input", "menu"]
  static values = { candidates: Array }

  connect() {
    this.open = false
    this.active = 0
    this.matches = []
    this.token = null

    this.onKeydown = this.onKeydown.bind(this)
    this.onInput = this.onInput.bind(this)
    this.onClickOutside = this.onClickOutside.bind(this)

    // Capture phase on the wrapper so we can intercept Enter before the
    // textarea's submit-on-enter action fires.
    this.element.addEventListener("keydown", this.onKeydown, true)
    this.inputTarget.addEventListener("input", this.onInput)
    document.addEventListener("click", this.onClickOutside)
  }

  disconnect() {
    this.element.removeEventListener("keydown", this.onKeydown, true)
    this.inputTarget.removeEventListener("input", this.onInput)
    document.removeEventListener("click", this.onClickOutside)
  }

  onInput() {
    const token = this.currentToken()
    if (!token) return this.close()

    const query = token.query.toLowerCase()
    this.matches = this.candidatesValue
      .filter((c) => c.sigil === token.sigil && c.label.toLowerCase().includes(query))
      .slice(0, 6)
    if (this.matches.length === 0) return this.close()

    this.token = token
    this.active = 0
    this.render()
  }

  // The sigil + query immediately before the caret, at a word boundary, or null.
  currentToken() {
    const el = this.inputTarget
    const before = el.value.slice(0, el.selectionStart)
    const match = before.match(/(^|\s)([@#$])([^\n@#$]*)$/)
    if (!match) return null

    const query = match[3]
    return { sigil: match[2], query, start: el.selectionStart - query.length - 1, end: el.selectionStart }
  }

  onKeydown(event) {
    if (!this.open) return

    switch (event.key) {
      case "ArrowDown": event.preventDefault(); this.move(1); break
      case "ArrowUp": event.preventDefault(); this.move(-1); break
      case "Enter":
      case "Tab": event.preventDefault(); event.stopPropagation(); this.select(this.active); break
      case "Escape": event.preventDefault(); event.stopPropagation(); this.close(); break
    }
  }

  move(delta) {
    this.active = (this.active + delta + this.matches.length) % this.matches.length
    this.render()
  }

  select(index) {
    const choice = this.matches[index]
    if (!choice || !this.token) return this.close()

    const el = this.inputTarget
    // People insert a self-delimiting, code-bearing token so duplicate names
    // resolve unambiguously; events/stays insert their plain sigil + name.
    const insert = choice.code
      ? `<@${choice.label}!${choice.code}> `
      : `${this.token.sigil}${choice.label} `
    el.value = el.value.slice(0, this.token.start) + insert + el.value.slice(this.token.end)
    const caret = this.token.start + insert.length
    el.setSelectionRange(caret, caret)
    this.close()
    el.focus()
    el.dispatchEvent(new Event("input", { bubbles: true })) // let the autogrow controller resize
  }

  render() {
    this.menuTarget.innerHTML = this.matches
      .map((c, i) =>
        `<li class="mention-option ${i === this.active ? "mention-option-active" : ""}" data-index="${i}">` +
        this.optionInner(c) +
        `</li>`
      )
      .join("")
    this.menuTarget.hidden = false
    this.open = true

    this.menuTarget.querySelectorAll("li").forEach((li) => {
      // mousedown (not click) so the textarea keeps focus through the selection.
      li.addEventListener("mousedown", (event) => {
        event.preventDefault()
        this.select(Number(li.dataset.index))
      })
    })
  }

  close() {
    this.open = false
    this.matches = []
    this.token = null
    if (this.hasMenuTarget) {
      this.menuTarget.hidden = true
      this.menuTarget.innerHTML = ""
    }
  }

  onClickOutside(event) {
    if (!this.element.contains(event.target)) this.close()
  }

  // A person shows avatar + name + muted friend code (to tell namesakes apart);
  // an event/stay just shows its sigil + name.
  optionInner(c) {
    const name = this.escape(c.label)
    if (!c.code) return `<span class="text-app-muted">${c.sigil}</span> ${name}`

    const avatar = c.avatar
      ? `<img src="${this.escape(c.avatar)}" alt="" class="mention-avatar">`
      : `<span class="mention-avatar mention-avatar-fallback">${this.escape(c.initial || "")}</span>`
    return `${avatar}<span>${name}</span> <span class="text-app-muted">#${this.escape(c.code)}</span>`
  }

  escape(text) {
    const node = document.createElement("div")
    node.textContent = text
    return node.innerHTML
  }
}
