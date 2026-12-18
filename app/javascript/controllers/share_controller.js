import { Controller } from "@hotwired/stimulus"

/**
 * Opens the phone's share sheet (WhatsApp, Viber, Messenger…), which is how
 * most listings get passed around. Falls back to copying the link.
 */
export default class extends Controller {
  static values = { title: String, url: String, copied: String }

  /** Shares the page, or copies its link where sharing is not available. */
  async share() {
    if (navigator.share) {
      try {
        await navigator.share({ title: this.titleValue, url: this.urlValue })
      } catch {
        // The user closed the share sheet.
      }
      return
    }
    await navigator.clipboard?.writeText(this.urlValue)
    if (this.copiedValue) window.alert(this.copiedValue)
  }
}
