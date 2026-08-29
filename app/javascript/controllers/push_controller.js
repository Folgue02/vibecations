import { Controller } from "@hotwired/stimulus"

// The browser half of push: register the worker, ask permission, hand the
// subscription to the server.
//
// Permission is only ever asked **on a tap**. Browsers penalise sites that
// prompt on load — Chrome blocks the prompt outright for people who habitually
// dismiss it — and a permission denied once cannot be asked for again from the
// page, only unpicked in browser settings. So the toggle is the gesture.
export default class extends Controller {
  static targets = [ "toggle", "state", "unsupported" ]
  static values = { publicKey: String, path: String, testPath: String }

  connect() {
    if (!this.supported) {
      this.element.dataset.pushSupport = "no"
      return
    }
    this.refresh()
  }

  get supported() {
    return "serviceWorker" in navigator && "PushManager" in window && "Notification" in window
  }

  async refresh() {
    // Never claim "off" before we know: the answer is asynchronous, and a toggle
    // that flickers off is one people re-tick, which subscribes them twice.
    this.say("Checking this device…")

    const registration = await this.registration()
    const subscription = registration ? await registration.pushManager.getSubscription() : null
    this.toggleTarget.checked = !!subscription

    if (Notification.permission === "denied") {
      return this.say("Blocked in your browser's settings — you'll have to allow notifications for this site there.")
    }
    if (subscription) return this.say("On for this device.")

    // Why it is off matters: "the worker went away" and "you never turned it on"
    // look identical in the toggle and need completely different fixes.
    this.say(registration
      ? `Off for this device. (permission: ${Notification.permission}, worker: registered, subscription: none)`
      : `Off for this device. (permission: ${Notification.permission}, worker: none)`)
  }

  async toggle() {
    this.toggleTarget.checked ? await this.subscribe() : await this.unsubscribe()
  }

  async subscribe() {
    try {
      const registration = await navigator.serviceWorker.register("/service-worker")
      await navigator.serviceWorker.ready

      const permission = await Notification.requestPermission()
      if (permission !== "granted") {
        this.toggleTarget.checked = false
        return this.say("Not allowed. You can change it in your browser's site settings.")
      }

      const subscription = await registration.pushManager.subscribe({
        userVisibleOnly: true,
        applicationServerKey: urlBase64ToUint8Array(this.publicKeyValue)
      })
      // toJSON() nests the keys — { endpoint, keys: { p256dh, auth } } — and the
      // server wants them flat. Getting this wrong is silent: the browser is
      // subscribed, the toggle looks on, and nothing is ever delivered.
      const { endpoint, keys } = subscription.toJSON()
      const response = await this.send(this.pathValue, { endpoint, ...keys })
      if (!response.ok) {
        this.toggleTarget.checked = false
        return this.say("Your browser agreed, but the server wouldn't record it.")
      }
      this.say("On for this device.")
    } catch (error) {
      this.toggleTarget.checked = false
      this.say("This device wouldn't turn them on.")
      console.error("[push]", error)
    }
  }

  async unsubscribe() {
    const subscription = await this.existing()
    if (!subscription) return this.say("Off for this device.")

    // Tell the server first: if the browser forgets locally but the row
    // survives, we keep pushing to a device that has opted out.
    await this.send(this.pathValue, { endpoint: subscription.endpoint }, "DELETE")
    await subscription.unsubscribe()
    this.say("Off for this device.")
  }

  // "Is it me, the browser, or the server?" in one tap.
  async sendTest() {
    this.say("Sending…")
    const response = await fetch(this.testPathValue, {
      method: "POST",
      headers: { "X-CSRF-Token": document.querySelector("meta[name='csrf-token']")?.content }
    })
    if (response.ok) {
      this.say("Sent. If nothing appeared, the browser accepted it but didn't show it — check your OS notification settings for your browser.")
    } else {
      const payload = await response.json().catch(() => ({}))
      this.say(payload.error || "The server couldn't send it.")
    }
  }

  // On a fresh page load `getRegistration()` can resolve empty while the worker
  // is still being attached, which showed as the toggle un-ticking itself after
  // a save even though the browser was still subscribed. `ready` waits for an
  // active worker — but it never resolves when there is genuinely none, so it is
  // raced against a timeout rather than awaited outright.
  async existing() {
    const registration = await this.registration()
    return registration ? registration.pushManager.getSubscription() : null
  }

  async registration() {
    let registration = await navigator.serviceWorker.getRegistration()
    if (!registration) {
      registration = await Promise.race([
        navigator.serviceWorker.ready,
        new Promise((resolve) => setTimeout(() => resolve(null), 2000))
      ])
    }
    return registration
  }

  async send(url, body, method = "POST") {
    return fetch(url, {
      method: method,
      headers: {
        "Content-Type": "application/json",
        "X-CSRF-Token": document.querySelector("meta[name='csrf-token']")?.content
      },
      body: JSON.stringify({ ...body, label: deviceLabel() })
    })
  }

  say(text) {
    if (this.hasStateTarget) this.stateTarget.textContent = text
  }
}

// The applicationServerKey has to be raw bytes; VAPID keys travel as URL-safe
// base64.
function urlBase64ToUint8Array(base64String) {
  const padding = "=".repeat((4 - (base64String.length % 4)) % 4)
  const base64 = (base64String + padding).replace(/-/g, "+").replace(/_/g, "/")
  const raw = window.atob(base64)
  return Uint8Array.from([ ...raw ].map((char) => char.charCodeAt(0)))
}

// Only so someone can tell one device from another when revoking.
function deviceLabel() {
  const ua = navigator.userAgent
  if (/iPhone|iPad/.test(ua)) return "iPhone or iPad"
  if (/Android/.test(ua)) return "Android"
  if (/Macintosh/.test(ua)) return "Mac"
  if (/Windows/.test(ua)) return "Windows"
  return "This device"
}
