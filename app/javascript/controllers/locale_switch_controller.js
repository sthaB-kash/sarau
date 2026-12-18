import { Controller } from "@hotwired/stimulus"

/**
 * Remembers the language a visitor picked, so the next visit to "/" opens in it.
 * Set from the browser rather than the server, so pages the CDN caches never
 * send a cookie.
 */
export default class extends Controller {
  static values = { locale: String }

  remember() {
    document.cookie = `locale=${this.localeValue}; path=/; max-age=31536000; samesite=lax`
  }
}
