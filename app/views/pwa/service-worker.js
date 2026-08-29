// The service worker: the only part of the app that runs when the app isn't
// open, which is the whole point of push. Deliberately nothing else lives here
// — no offline caching, no fetch handler — so there is no stale-asset class of
// bug to debug later.
//
// The payload is built by WebPushDelivery: { title, body, path, tag }.

self.addEventListener("push", (event) => {
  if (!event.data) return

  let payload = {}
  try {
    payload = event.data.json()
  } catch {
    payload = { title: "Vibecations", body: event.data.text() }
  }

  event.waitUntil(alreadyLooking(payload.path).then((looking) => {
    // Buzzing someone about a message they are watching arrive is the fastest
    // way to have notifications turned off for good.
    if (looking) return

    return self.registration.showNotification(payload.title || "Vibecations", {
      body: payload.body,
      icon: "/icon.png",
      badge: "/icon.png",
      // Same tag replaces rather than stacks: ten messages in one channel are
      // one thing you have not read, not ten separate interruptions.
      tag: payload.tag,
      data: { path: payload.path || "/" }
    })
  }))
})

// Is a window open, focused, and already showing the thing this is about?
//
// `visibilityState` rather than `focused`: a browser window can be the focused
// client while the user is on another tab, and that tab is exactly the case
// worth interrupting.
//
// The comparison includes the query string, because a trip's chat and its map
// are the same pathname with a different ?tab= — being on the map is not being
// in the conversation.
async function alreadyLooking(path) {
  if (!path) return false

  const windows = await self.clients.matchAll({ type: "window", includeUncontrolled: true })
  return windows.some((client) => {
    if (client.visibilityState !== "visible") return false

    const open = new URL(client.url)
    const target = new URL(path, open.origin)
    return open.pathname === target.pathname && open.search === target.search
  })
}

// Tapping should land in the app you already have open, not a second copy of it.
self.addEventListener("notificationclick", (event) => {
  event.notification.close()
  const path = (event.notification.data && event.notification.data.path) || "/"

  event.waitUntil(
    self.clients.matchAll({ type: "window", includeUncontrolled: true }).then((windows) => {
      for (const client of windows) {
        if ("focus" in client) {
          if ("navigate" in client) client.navigate(path)
          return client.focus()
        }
      }
      if (self.clients.openWindow) return self.clients.openWindow(path)
    })
  )
})
