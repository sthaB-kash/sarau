import { Controller } from "@hotwired/stimulus"

/**
 * Shows "Sign in" or "Account" in the header. The header is on pages the CDN
 * caches for everyone, so the server cannot choose; the browser does, from a
 * cookie that only says whether this visitor is signed in.
 */
export default class extends Controller {
  static targets = ["signedIn", "signedOut"]

  /** Swaps the links as soon as the header appears, and after every Turbo visit. */
  connect() {
    const signedIn = document.cookie.split("; ").includes("signed_in=1")
    this.signedInTargets.forEach((element) => { element.hidden = !signedIn })
    this.signedOutTargets.forEach((element) => { element.hidden = signedIn })
  }
}
