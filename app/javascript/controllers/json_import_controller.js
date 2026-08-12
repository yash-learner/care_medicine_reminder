import { Controller } from "@hotwired/stimulus"

export default class extends Controller {
  static targets = [ "textarea", "file" ]

  async readFile() {
    const file = this.fileTarget.files[0]
    if (!file) return

    this.textareaTarget.value = await file.text()
  }
}
