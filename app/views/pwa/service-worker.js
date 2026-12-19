// Sarau's service worker. It keeps the app usable on a weak connection
// without ever showing one person's data to another:
//
// - pages are network first and are cached only when the server marked them
//   public (search, listings, legal pages), so private pages are never stored
// - Turbo Frame requests (save, contact, report) and anything under /admin,
//   /api or /account always go to the network
// - digested assets and same-origin photos are cache first, and the photo
//   cache is trimmed so it never grows without limit
// - when the network is down and nothing is cached, an offline page shows

const VERSION = "v2"
const STATIC_CACHE = `sarau-static-${VERSION}`
const PAGE_CACHE = `sarau-pages-${VERSION}`
const PHOTO_CACHE = `sarau-photos-${VERSION}`
const OFFLINE_URL = "/offline.html"
const PAGE_LIMIT = 40
const PHOTO_LIMIT = 200
const NETWORK_TIMEOUT_MS = 5000
const NEVER_CACHE = [/^\/admin/, /^\/api\//, /^\/(ne|en)\/account/, /^\/(ne|en)\/(verification|session)/, /^\/up$/]

self.addEventListener("install", (event) => {
  event.waitUntil(
    caches.open(STATIC_CACHE)
      .then((cache) => cache.addAll([OFFLINE_URL, "/icon-192.png", "/logo.svg"]))
      .then(() => self.skipWaiting())
  )
})

self.addEventListener("activate", (event) => {
  const current = [STATIC_CACHE, PAGE_CACHE, PHOTO_CACHE]
  event.waitUntil(
    caches.keys()
      .then((keys) => Promise.all(keys.filter((key) => !current.includes(key)).map((key) => caches.delete(key))))
      .then(() => self.clients.claim())
  )
})

self.addEventListener("fetch", (event) => {
  const request = event.request
  if (request.method !== "GET") return

  const url = new URL(request.url)
  if (url.origin !== self.location.origin) return
  if (NEVER_CACHE.some((pattern) => pattern.test(url.pathname))) return
  if (request.headers.has("Turbo-Frame")) return

  if (url.pathname.startsWith("/assets/")) {
    event.respondWith(cacheFirst(request, STATIC_CACHE))
  } else if (request.destination === "image" || url.pathname.startsWith("/photos/")) {
    event.respondWith(cacheFirst(request, PHOTO_CACHE, PHOTO_LIMIT))
  } else if (request.mode === "navigate" || request.headers.get("Accept")?.includes("text/html")) {
    event.respondWith(networkFirstPage(request))
  }
})

async function cacheFirst(request, cacheName, limit) {
  const cached = await caches.match(request)
  if (cached) return cached

  const response = await fetch(request)
  if (response.ok && response.type === "basic") {
    const cache = await caches.open(cacheName)
    await cache.put(request, response.clone())
    if (limit) trim(cacheName, limit)
  }
  return response
}

async function networkFirstPage(request) {
  try {
    const response = await withTimeout(fetch(request), NETWORK_TIMEOUT_MS)
    if (response.ok && isPublic(response)) {
      const cache = await caches.open(PAGE_CACHE)
      await cache.put(request, response.clone())
      trim(PAGE_CACHE, PAGE_LIMIT)
    }
    return response
  } catch {
    return (await caches.match(request)) || (await caches.match(OFFLINE_URL))
  }
}

function isPublic(response) {
  const cacheControl = response.headers.get("Cache-Control") || ""
  return /\bpublic\b/.test(cacheControl) && !/no-store|private/.test(cacheControl) && !response.headers.has("Set-Cookie")
}

function withTimeout(promise, ms) {
  return new Promise((resolve, reject) => {
    const timer = setTimeout(() => reject(new Error("timeout")), ms)
    promise.then((value) => { clearTimeout(timer); resolve(value) }, (error) => { clearTimeout(timer); reject(error) })
  })
}

// Oldest entries go first; Cache Storage keeps insertion order.
async function trim(cacheName, limit) {
  const cache = await caches.open(cacheName)
  const keys = await cache.keys()
  await Promise.all(keys.slice(0, Math.max(0, keys.length - limit)).map((key) => cache.delete(key)))
}
