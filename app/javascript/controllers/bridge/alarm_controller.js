import { BridgeComponent } from "@hotwired/hotwire-native-bridge"

export default class extends BridgeComponent {
  static component = "alarm"
  static values = { url: String }

  connect() {
    super.connect()
    if (!this.enabled) return

    this.send("prepare", {}, () => this.sync())
  }

  sync(event) {
    event?.preventDefault()
    if (!this.enabled) return

    this.fetchCalendar().then((calendar) => {
      this.send("sync", calendar)
    }).catch(() => {
      this.send("sync", { occurrences: [], error: "Could not load upcoming doses." })
    })
  }

  async fetchCalendar() {
    const response = await fetch(this.urlValue, {
      headers: { Accept: "application/json" },
      credentials: "same-origin"
    })
    if (!response.ok) throw new Error("calendar fetch failed")
    return await response.json()
  }
}
