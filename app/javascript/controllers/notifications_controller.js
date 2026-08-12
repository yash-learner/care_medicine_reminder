import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static values = {
    vapidPublicKey: String,
    subscriptionsUrl: String,
    serviceWorkerUrl: String
  }

  async subscribe(event) {
    event.preventDefault()

    if (!("serviceWorker" in navigator) || !("PushManager" in window)) {
      alert("This browser does not support web push.")
      return
    }

    const permission = await Notification.requestPermission()
    if (permission !== "granted") {
      alert("Notifications were not allowed. You can enable them in the browser settings.")
      return
    }

    const registration = await navigator.serviceWorker.register(this.serviceWorkerUrlValue, { scope: "/" })
    await navigator.serviceWorker.ready
    const subscription = await registration.pushManager.subscribe({
      userVisibleOnly: true,
      applicationServerKey: this.applicationServerKey()
    })
    const json = subscription.toJSON()

    const response = await fetch(this.subscriptionsUrlValue, {
      method: "POST",
      headers: {
        "Content-Type": "application/json",
        Accept: "application/json",
        "X-CSRF-Token": document.querySelector('meta[name="csrf-token"]').content
      },
      body: JSON.stringify({
        push_subscription: {
          endpoint: json.endpoint,
          p256dh: json.keys.p256dh,
          auth: json.keys.auth
        }
      })
    })

    if (!response.ok) {
      alert("Could not save this browser's push subscription.")
      return
    }

    window.location.reload()
  }

  applicationServerKey() {
    const padding = "=".repeat((4 - this.vapidPublicKeyValue.length % 4) % 4)
    const base64 = (this.vapidPublicKeyValue + padding).replace(/-/g, "+").replace(/_/g, "/")
    const raw = atob(base64)
    return Uint8Array.from([ ...raw ].map((char) => char.charCodeAt(0)))
  }
}
