// A trip broadcasts a *refresh* whenever anything on it changes (see
// BroadcastsTripRefresh), and Turbo answers it by re-fetching the page and
// morphing the result in. That is exactly right while you are reading, and
// exactly wrong while you are in the middle of something: a refresh landing on
// an open dialog re-renders the form under your hands and takes back what you
// had typed.
//
// So a refresh that arrives while a dialog is open — or while the tab is in the
// background, where nobody is reading it — is *held*, and applied when the page
// is worth updating again. Held refreshes collapse into one: five friends
// editing while you fill in a form is still one page to catch up on.
//
// Only broadcasts are held. A refresh from your own submit is a redirect, not a
// stream action, and never comes through here.
// Turbo is loaded as a bundle without named exports here (importmap pins
// turbo.min.js), so the action is taken off the global it installs.
const actions = window.Turbo.StreamActions
const original = actions.refresh
// The stream element itself is kept, not a flag: replaying Turbo's own action on
// it is the only way to be sure a held refresh behaves exactly like a live one.
let held = null
let watch = null

actions.refresh = function () {
  if (!busy()) return original.call(this)

  held = this
  // Watched, not listened for: a <dialog>'s `close` event is fired as a queued
  // task, and the modal controller removes the element in the meantime — so the
  // event lands on a detached node and never reaches this document at all.
  watch ||= setInterval(release, 200)
}

// A page nobody is looking at is not worth rendering. A trip left open in a
// background tab all day would otherwise re-render on every edit anyone makes,
// and the reader sees the result of exactly one of those: the last.
document.addEventListener("visibilitychange", release)

function release() {
  if (busy() || !held) return

  clearInterval(watch)
  watch = null
  const stream = held
  held = null
  original.call(stream)
}

// The two moments an update must wait: a form open in front of the reader, and a
// tab they aren't looking at.
function busy() {
  return document.visibilityState === "hidden" || dialogOpen()
}

// The chat frame is not the page's to re-render. Its content came from its own
// navigation and it has its own cable stream, but the trip page renders the frame
// *empty* — so morphing it would close the conversation someone is reading and
// throw away their scroll. Left alone entirely.
document.addEventListener("turbo:before-morph-element", (event) => {
  const element = event.target
  if (element.tagName === "TURBO-FRAME" && element.id === "chat" && element.src) {
    event.preventDefault()
  }
})

function dialogOpen() {
  return document.querySelector("dialog[open]") !== null
}
