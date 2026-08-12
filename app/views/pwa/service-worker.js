self.addEventListener("push", async (event) => {
  const payload = event.data ? await event.data.json() : { title: "CARE medicine reminder", options: {} }
  const title = payload.title || "CARE medicine reminder"
  const options = payload.options || {}
  event.waitUntil(self.registration.showNotification(title, options))
})

self.addEventListener("notificationclick", function(event) {
  event.notification.close()
  const path = event.notification.data && event.notification.data.path ? event.notification.data.path : "/"
  event.waitUntil(
    clients.matchAll({ type: "window" }).then((clientList) => {
      for (let i = 0; i < clientList.length; i++) {
        let client = clientList[i]
        let clientPath = (new URL(client.url)).pathname

        if (clientPath == path && "focus" in client) {
          return client.focus()
        }
      }

      if (clients.openWindow) {
        return clients.openWindow(path)
      }
    })
  )
})
