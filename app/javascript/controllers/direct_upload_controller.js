import { Controller } from "@hotwired/stimulus"
import { DirectUpload } from "@rails/activestorage"

const MAX_EDGE = 2048
const JPEG_QUALITY = 0.82

/**
 * A multi-image picker that uploads straight to storage. It exists because most
 * people posting use cheap Android phones on slow data: each image is shrunk on
 * the phone first, uploaded one at a time with its own progress bar, and then
 * polled until the server has finished processing it.
 *
 * Re-encoding through a canvas also drops EXIF and GPS data before the file
 * leaves the phone. The server strips it again, so this is not the only guard.
 *
 * Works with any endpoint that speaks Active Storage's direct-upload JSON and
 * returns `photo: { id, status, url }`, plus `POST <url>/:id/processing` and
 * `GET <url>/:id`.
 */
export default class extends Controller {
  static targets = ["input", "list", "template", "count"]
  static values = {
    url: String,
    fieldName: String,
    max: { type: Number, default: 15 },
    maxBytes: { type: Number, default: 12 * 1024 * 1024 },
    messages: Object
  }

  connect() {
    this.queue = Promise.resolve()
    this.timers = new Set()
    this.#updateCount()
  }

  disconnect() {
    this.timers.forEach((timer) => clearTimeout(timer))
    this.timers.clear()
  }

  /**
   * Queues the picked files, up to the limit, so a slow connection uploads one
   * at a time instead of making every photo slower.
   */
  pick() {
    const room = Math.max(this.maxValue - this.#items.length, 0)
    const files = Array.from(this.inputTarget.files).slice(0, room)
    if (this.inputTarget.files.length > files.length) this.#warn(this.messagesValue.tooMany)
    files.forEach((file) => {
      const item = this.#addItem()
      this.queue = this.queue.then(() => this.#upload(file, item))
    })
    this.inputTarget.value = ""
  }

  /**
   * Takes a photo out of the form and deletes it on the server, so abandoned
   * uploads do not wait a day for the cleanup job.
   */
  remove(event) {
    const item = event.target.closest("[data-upload-item]")
    const id = item.dataset.uploadId
    item.remove()
    this.#updateCount()
    if (id) this.#request("DELETE", `${this.urlValue}/${id}`)
  }

  #addItem() {
    const item = this.templateTarget.content.firstElementChild.cloneNode(true)
    this.listTarget.append(item)
    this.#updateCount()
    return item
  }

  async #upload(file, item) {
    if (!item.isConnected) return
    this.#setStatus(item, this.messagesValue.preparing)
    let blob
    try {
      blob = await this.#compress(file)
    } catch {
      blob = file // The browser could not decode it; let the server decide.
    }
    if (blob.size > this.maxBytesValue) return this.#fail(item, this.messagesValue.tooLarge)

    item.querySelector("img").src = URL.createObjectURL(blob)
    const upload = new DirectUpload(this.#asFile(blob, file), this.urlValue, {
      directUploadWillStoreFileWithXHR: (xhr) => {
        xhr.upload.addEventListener("progress", (event) => this.#setProgress(item, event.loaded / event.total))
      }
    })

    this.#setStatus(item, this.messagesValue.uploading)
    const attributes = await new Promise((resolve) => upload.create((error, data) => resolve(error ? null : data)))
    if (!attributes?.photo) return this.#fail(item, this.messagesValue.failed)

    const id = attributes.photo.id
    item.dataset.uploadId = id
    const input = item.querySelector("input[type=hidden]")
    input.name = this.fieldNameValue
    input.value = id
    this.#setProgress(item, 1)

    try {
      const response = await this.#request("POST", `${this.urlValue}/${id}/processing`)
      if (!response.ok) throw new Error(`processing request failed: ${response.status}`)
    } catch {
      return this.#fail(item, this.messagesValue.failed)
    }
    this.#setStatus(item, this.messagesValue.processing)
    this.#poll(item, id, 0)
  }

  #poll(item, id, attempt) {
    if (!item.isConnected || attempt > 40) return
    const timer = setTimeout(async () => {
      this.timers.delete(timer)
      let photo = null
      try {
        const response = await this.#request("GET", `${this.urlValue}/${id}`)
        if (response.ok) photo = await response.json()
      } catch {
        // Offline for a moment: try again on the next tick.
      }
      if (photo?.status === "ready") {
        item.querySelector("img").src = photo.url
        item.dataset.state = "ready"
        this.#setStatus(item, this.messagesValue.ready)
      } else if (photo?.status === "failed") {
        this.#fail(item, this.messagesValue.rejected)
      } else {
        this.#poll(item, id, attempt + 1)
      }
    }, Math.min(1500 + attempt * 500, 5000))
    this.timers.add(timer)
  }

  async #compress(file) {
    const bitmap = await createImageBitmap(file, { imageOrientation: "from-image" })
    const scale = Math.min(1, MAX_EDGE / Math.max(bitmap.width, bitmap.height))
    const canvas = document.createElement("canvas")
    canvas.width = Math.round(bitmap.width * scale)
    canvas.height = Math.round(bitmap.height * scale)
    canvas.getContext("2d").drawImage(bitmap, 0, 0, canvas.width, canvas.height)
    bitmap.close()
    return new Promise((resolve, reject) => {
      canvas.toBlob((blob) => (blob ? resolve(blob) : reject(new Error("encode failed"))), "image/jpeg", JPEG_QUALITY)
    })
  }

  #asFile(blob, original) {
    if (blob === original) return original
    const name = original.name.replace(/\.[^.]+$/, "") || "photo"
    return new File([blob], `${name}.jpg`, { type: "image/jpeg" })
  }

  #setProgress(item, fraction) {
    item.querySelector("progress").value = Math.round(fraction * 100)
  }

  #setStatus(item, text) {
    item.querySelector("[data-upload-status]").textContent = text || ""
  }

  #fail(item, message) {
    item.dataset.state = "failed"
    item.querySelector("input[type=hidden]").removeAttribute("name")
    this.#setStatus(item, message)
  }

  #warn(message) {
    if (this.hasCountTarget) this.countTarget.title = message
    if (message) window.alert(message)
  }

  #updateCount() {
    if (this.hasCountTarget) this.countTarget.textContent = `${this.#items.length}/${this.maxValue}`
  }

  #request(method, url) {
    return fetch(url, {
      method,
      headers: { "X-CSRF-Token": this.#csrfToken, Accept: "application/json" },
      credentials: "same-origin"
    })
  }

  get #items() {
    return this.listTarget.querySelectorAll("[data-upload-item]")
  }

  get #csrfToken() {
    return document.querySelector('meta[name="csrf-token"]')?.content
  }
}
