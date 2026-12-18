import { Controller } from "@hotwired/stimulus"

/**
 * Fills a form's lat/lng fields from the phone's location and submits it. The
 * position is rounded to 3 decimals (about 100 m) here in the browser, so an
 * exact position never reaches a URL, a log or the server.
 */
export default class extends Controller {
  static targets = ["lat", "lng", "button", "error"]

  /** Asks for the phone's position for a "near me" search. */
  locate() {
    if (!navigator.geolocation) return this.#showError()
    this.buttonTarget.disabled = true
    navigator.geolocation.getCurrentPosition(
      ({ coords }) => {
        this.latTarget.value = coords.latitude.toFixed(3)
        this.lngTarget.value = coords.longitude.toFixed(3)
        const area = this.element.querySelector("select[name=area]")
        if (area) area.value = ""
        this.element.requestSubmit()
      },
      () => {
        this.buttonTarget.disabled = false
        this.#showError()
      },
      { enableHighAccuracy: false, timeout: 15000, maximumAge: 300000 }
    )
  }

  /** Picking an area replaces "near me", so the two never fight. */
  chooseArea() {
    this.latTarget.value = ""
    this.lngTarget.value = ""
    this.element.requestSubmit()
  }

  /** Submits right away for one-tap controls such as rent/sale. */
  submit() {
    this.element.requestSubmit()
  }

  #showError() {
    if (this.hasErrorTarget) this.errorTarget.classList.remove("hidden")
  }
}
