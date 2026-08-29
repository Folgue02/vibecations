import { Controller } from "@hotwired/stimulus"

// Give up this browser's push subscription on the way out.
//
// Subscriptions belong to a *browser*, not a session, so one left behind after
// sign-out keeps delivering — to whoever signs in next on the same machine. That
// is a leak rather than an annoyance, which is why it happens before the request
// rather than being cleaned up later.
//
// Only this browser: signing out on a laptop must not silence a phone.
export default class extends Controller {
  static values = { url: String }

  async release(event) {
    // Second pass: the work is done, let the form through.
    if (this.released) return

    event.preventDefault()
    // Signing out must never be blocked by a push service that won't answer.
    await Promise.race([ this.forget(), new Promise((resolve) => setTimeout(resolve, 1500)) ])
    this.released = true
    this.element.requestSubmit()
  }

  async forget() {
    try {
      if (!("serviceWorker" in navigator)) return

      const registration = await navigator.serviceWorker.getRegistration()
      const subscription = await registration?.pushManager.getSubscription()
      if (!subscription) return

      // The server first: a row that outlives the browser's own record is the
      // one that keeps buzzing.
      await fetch(this.urlValue, {
        method: "DELETE",
        headers: {
          "Content-Type": "application/json",
          "X-CSRF-Token": document.querySelector("meta[name='csrf-token']")?.content
        },
        body: JSON.stringify({ endpoint: subscription.endpoint })
      })
      await subscription.unsubscribe()
    } catch (error) {
      console.error("[push] sign-out", error)
    }
  }
}
