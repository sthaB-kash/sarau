import { Controller } from "@hotwired/stimulus"

/**
 * A Leaflet map that is downloaded only when it is shown, because the map code
 * and tiles are heavy on slow mobile data. Used both to place a pin in a form
 * (editable) and to show a set of markers (search results, a listing).
 *
 * The tile URL comes from the server (MAP_TILE_URL), so the provider can change
 * without touching code.
 */
export default class extends Controller {
  static targets = ["canvas", "lat", "lng", "hint"]
  static values = {
    tileUrl: String,
    attribution: String,
    stylesheet: String,
    center: Array,
    zoom: { type: Number, default: 14 },
    markers: { type: Array, default: [] },
    editable: Boolean
  }

  async connect() {
    this.#loadStylesheet()
    // The vendored build is Leaflet's ES module, which has named exports only (no default).
    const L = await import("leaflet")
    if (!this.element.isConnected) return
    this.L = L
    this.map = L.map(this.canvasTarget, { zoomControl: true, attributionControl: true })
    L.tileLayer(this.tileUrlValue, { attribution: this.attributionValue, maxZoom: 19 }).addTo(this.map)
    this.map.setView(this.#initialCenter(), this.zoomValue)

    if (this.editableValue) this.#setUpPin()
    this.markersValue.forEach((marker) => this.#addMarker(marker))
    if (this.markersValue.length > 1) {
      this.map.fitBounds(this.markersValue.map((marker) => [marker.lat, marker.lng]), { padding: [32, 32] })
    }
  }

  disconnect() {
    this.map?.remove()
    this.map = null
  }

  /**
   * Moves the pin to where the phone says it is. A typed address is hard on a
   * phone; most owners post while standing in the room.
   */
  locate() {
    navigator.geolocation?.getCurrentPosition(
      ({ coords }) => {
        this.#placePin([coords.latitude, coords.longitude])
        this.map.setView([coords.latitude, coords.longitude], 17)
      },
      () => {},
      { enableHighAccuracy: true, timeout: 10000 }
    )
  }

  #setUpPin() {
    if (this.latTarget.value && this.lngTarget.value) {
      this.#placePin([parseFloat(this.latTarget.value), parseFloat(this.lngTarget.value)])
    }
    this.map.on("click", (event) => this.#placePin([event.latlng.lat, event.latlng.lng]))
  }

  #placePin(latlng) {
    if (!this.pin) {
      this.pin = this.L.marker(latlng, { draggable: true, icon: this.#icon("pin") }).addTo(this.map)
      this.pin.on("dragend", () => this.#writePin(this.pin.getLatLng()))
    }
    this.pin.setLatLng(latlng)
    this.#writePin(this.pin.getLatLng())
  }

  #writePin({ lat, lng }) {
    this.latTarget.value = lat.toFixed(6)
    this.lngTarget.value = lng.toFixed(6)
    if (this.hasHintTarget) this.hintTarget.hidden = true
  }

  #addMarker({ lat, lng, label, url }) {
    const marker = this.L.marker([lat, lng], { icon: this.#icon(label ? "price" : "pin", label) }).addTo(this.map)
    if (url) marker.on("click", () => window.Turbo?.visit(url))
  }

  #icon(kind, label) {
    if (kind === "price") {
      const element = document.createElement("span")
      element.className = "map-price"
      element.textContent = label
      return this.L.divIcon({ className: "", html: element.outerHTML, iconSize: null })
    }
    return this.L.divIcon({ className: "", html: '<span class="map-pin"></span>', iconSize: [28, 28], iconAnchor: [14, 28] })
  }

  #initialCenter() {
    if (this.editableValue && this.latTarget.value) return [parseFloat(this.latTarget.value), parseFloat(this.lngTarget.value)]
    if (this.markersValue.length === 1) return [this.markersValue[0].lat, this.markersValue[0].lng]
    return this.centerValue.length === 2 ? this.centerValue : [27.7, 85.33]
  }

  #loadStylesheet() {
    if (!this.stylesheetValue || document.querySelector(`link[href="${this.stylesheetValue}"]`)) return
    const link = document.createElement("link")
    link.rel = "stylesheet"
    link.href = this.stylesheetValue
    document.head.append(link)
  }
}
