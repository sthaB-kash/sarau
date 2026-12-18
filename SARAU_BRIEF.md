# Build "Sarau" with Ruby on Rails

Build "Sarau" (सरौं, "let's move"), a mobile-first web app (installable PWA) for finding rooms, flats, apartments, houses, buildings, shops and land nearby in the Kathmandu Valley, Nepal. Owners list directly, so renters avoid broker fees. Expect heavy traffic and a very large number of photos, mostly from cheap Android phones on slow data.

## How to work

- The Rails app already exists in this repository: Rails 8.1, Ruby 3.3.6, PostgreSQL with PostGIS enabled, Tailwind, Solid Queue, Solid Cache and Kamal. Build on it. Do not run `rails new` again.
- I am an experienced Rails developer. Follow normal Rails conventions and keep the code simple, so I can maintain it myself.
- Use the `rails-cto` skills if they are installed. Where they conflict with this brief, follow this brief.
- Before phase 1, show me the plan, data model and gem list, and wait for my approval.
- Build one phase at a time. Put each phase on its own branch, with small commits and clear messages, using my Git identity. Never commit to `main`, force-push or merge. I review and merge.
- A phase is finished only when `bin/ci` passes. Then stop and tell me what to check. If I say "build all phases", carry on without stopping, with each new branch starting from the previous one.
- Keep `PROGRESS.md` up to date: what is finished, decisions made, what is untested, and questions for me.
- If something cannot be installed or tested, say so clearly. Never report untested work as working.
- Choose sensible defaults for small details. Ask me only if a decision is expensive to change later.
- Do not deploy, buy anything, send real SMS messages or use real credentials without asking me.

## Stack

- The Rails and Ruby versions already in the repository
- PostgreSQL 16 or newer + PostGIS, using `activerecord-postgis-adapter` and `rgeo`
- `db/structure.sql` instead of `schema.rb`. Make sure CI can load it.
- Hotwire (Turbo + Stimulus) and Tailwind CSS
- Solid Queue for background jobs. Solid Cache for caching and simple request throttling. No Redis or Sidekiq unless the load test proves we need them.
- Puma with 2 workers and 3 threads as a starting point, with YJIT and jemalloc enabled
- Active Storage direct uploads, with `image_processing` and libvips
- Cloudflare R2 for photos in production, with Cloudflare CDN in front. Use Active Storage's local disk service in development and tests, so the app runs without any cloud account. Include R2's CORS settings in the README.
- Leaflet map, with the tile URL set by an environment variable
- Rails I18n for Nepali and English
- Pundit for permissions, Administrate for the admin panel. Check that each new gem supports Rails 8.1 before adding it. If Administrate does not, build simple admin pages instead.
- Minitest for tests, Brakeman and bundler-audit for security checks
- PostgreSQL installed directly on my Linux machine for development, with `bin/setup` and `bin/dev`. Kamal for deployment, `.env.example`, README.

## Renters

1. Browse without an account. Search by "near me" (GPS) or by area: Baneshwor, Koteshwor, Kalanki, Kirtipur, Chabahil, Boudha, Balaju, Maharajgunj, Budhanilkantha, Thamel, Patan, Jawalakhel, Thimi, Bhaktapur.
2. Filters: rent or sale, type, price range, distance (1/3/5/10 km) and amenities (water, bike parking, car parking, wifi, attached bathroom, kitchen, furnished, balcony, sunny, pets).
3. Sort by nearest, newest or cheapest.
4. List and map views. Cards show photo, price, area and distance.
5. Detail page with photo gallery, save, share, report, and call or WhatsApp the owner. The phone number appears only after sign-in.
6. Search always needs rent or sale, with rent as the default, so monthly rents and sale prices never mix.
7. If nothing is found, offer a wider distance or fewer filters.

## Owners

1. Sign in with a Nepali mobile number and an SMS code. No passwords.
2. Post a listing: type, rent or sale, title, price in NPR, area, map pin, description, bedrooms, size in aana for land, amenities, and 1 to 15 photos.
3. "My listings": edit, mark as taken, renew.
4. Listings expire after 30 days unless renewed, so old posts do not fill the search. Remind the owner by SMS once, 3 days before, behind a setting that is off by default because SMS costs money.
5. When posting, the owner must say whether they are the owner or a broker. Show this on the listing and let renters filter out brokers.
6. At most 10 active listings per user, which a moderator can raise.

## Accounts and legal pages

- Users can edit their name and delete their account. Deleting it removes their listings, photos and phone number. Keep only what is needed for abuse records.
- Add Terms, Privacy and Safety pages in both languages, clearly marked as drafts for a lawyer to review. The Safety page warns users never to pay before visiting.

## Photos

- Compress on the phone before upload. Maximum 12 MB each. Show progress for each photo.
- Upload straight to storage with a short-lived signed URL, never through Rails. The local disk service in development is the only exception.
- Only signed-in users may request an upload URL. Active Storage's default direct upload endpoint is open to everyone, so replace or protect it.
- A background job checks the real file type and size, removes EXIF and GPS data, and makes WebP versions 400, 900 and 1600 px wide, plus a tiny blurred placeholder. Never resize during a web request.
- Keep originals in a private bucket and delete them after processing succeeds. Store the resized photos in a separate public bucket.
- Serve resized photos directly from CDN URLs, not through Rails redirect or proxy routes, with one-year immutable caching.
- Put photo jobs in their own queue with at most 2 running at a time, so uploads never slow down searches or delay SMS codes.
- Keep the 1600 px version as the permanent master copy, since the original is deleted.
- Delete photo files when their listing or account is deleted.
- Lazy-load images with `srcset`. Delete photos that are not attached to a listing after 24 hours.

## Search and traffic

- Put all search logic in one class, `ListingSearch`, with no search queries anywhere else.
- Use a PostGIS GiST index for active listings and cursor pagination. Never use OFFSET for public search.
- Prevent N+1 queries on listings and photos.
- Cache public search results and listing pages for 30 to 60 seconds in Solid Cache and at the CDN. Round coordinates in cache keys. Clear the cached listing as soon as it is edited, hidden or marked as taken. The CDN may stay up to 60 seconds behind.
- Put the language in the URL (`/ne/...` and `/en/...`), not only in a cookie. Otherwise the CDN would show people the wrong language.
- Round the user's GPS position to about 100 m in the browser before sending it, so exact positions never reach URLs or logs.
- Pages cached by the CDN must not set cookies or contain CSRF tokens or user details. Load signed-in parts separately. Never cache private responses.
- Include a seed task that can create 100,000 listings, and a load test. Report the real requests per second and p95 response time. Fix slow queries using `EXPLAIN ANALYZE`.

## Safety and privacy

- Store the exact location privately. Public search, map and distance use only a fixed point shifted by about 100 to 150 m. Reveal the exact pin together with the owner's contact.
- Choose the shifted point once when the pin is set, and store it. Change it only if the owner moves the pin. Never recalculate it on each request.
- Limit contact reveals to 30 per user per day.
- Count contact reveals, SMS sends and code attempts in normal PostgreSQL tables with safe concurrent updates, not in the cache. Clearing the cache must never reset these limits.
- SMS codes: Nepali mobile numbers only, stored as keyed hashes, 5-minute expiry, 5 attempts, and limits per phone and per IP. Many Nepali users share one IP address, so do not make IP limits too strict.
- Set a total daily SMS limit for the whole app, with an alert to admins, so an attacker cannot run up a large bill.
- Use Sparrow SMS in production. Print the code to the console in development only.
- Store sessions in a normal PostgreSQL table, with tokens saved as SHA-256 hashes. Use secure, httpOnly, SameSite cookies. Keep normal users signed in for 60 days.
- Use CSRF protection, a content security policy, strong parameters and ownership checks on every edit. No secrets in the code. The repository may be public, so never commit real data, phone numbers or keys.

## Admin

- Use Administrate at `/admin` for listings, users and reports.
- Build a custom moderation page: reported listings first, with photos, reasons and owner history on one screen, and one-click hide, restore, dismiss or ban.
- Dashboard, per day: new listings, active listings, new users, contact reveals, open reports and SMS codes sent. Cache these numbers for 10 minutes.
- Show failed background jobs with Mission Control Jobs, for admins only.
- Roles: admin (everything) and moderator (reports and listings only). Create the first admin from an `ADMIN_PHONES` environment variable.
- Require a fresh SMS code for admin sign-in, and end admin sessions after 12 hours.
- Record every admin action: who, what, when and why. Nobody can edit this log from the app.
- Paginate every table and never load full-size photos in lists.

## Design

- Nepali and English with a one-tap switch, including numbers (रु / Rs, lakh grouping).
- Deep indigo, marigold yellow and clean white. Self-hosted Mukta font for both scripts.
- Rails' `allow_browser versions: :modern` blocks many older Android phones. Replace it with the oldest versions Tailwind 4 supports (Chrome 111, Safari 16.4, Firefox 128), and show a friendly message in both languages to older browsers.
- Large tap targets, clear empty and error messages, and a layout that works well at 360 px wide.
- Each listing has its own URL and a preview image when shared on Facebook, Viber or WhatsApp.

## Server cost

- Everything except photo storage and the CDN must run well on one server with 2 CPU cores and 4 GB RAM: Rails, background jobs and PostgreSQL. Set memory limits for each service and tune PostgreSQL for this size.
- Set database pool sizes so that Puma, Solid Queue and Solid Cache together stay below PostgreSQL's connection limit.
- Start by running Solid Queue through its Puma plugin. Make it easy to move to a separate process or server later.
- Run the load test within these limits and tell me what runs out first.
- Load the map code and tiles only when the user opens a map. Use a tile provider whose terms allow our traffic. The public OpenStreetMap tile server is for development only.
- Keep the app stateless, so PostgreSQL or background jobs can move to another server by changing configuration only.
- Make daily database backups to a private R2 bucket, keep 14 days, and test a restore.

## Future Go search service

Prepare for this, but do not build it now.

- Create a PostgreSQL view, `public_listings`, with only active, unexpired listings and public fields. Never include phone numbers or exact locations. `ListingSearch` reads from this view.
- Serve search results as JSON at `/api/v1/search`, with a documented response format.
- Write search API tests that could run against any server, so a Go version can be proven to give the same results.
- Rails stays the only app that changes the database tables. Sign-in stays in Rails.
- Document how to create a read-only database user that can see only `public_listings`.

## Phases

1. Data model, `structure.sql`, bilingual URLs and layout, SMS sign-in, sessions, roles
2. Photo upload and processing
3. Creating listings, nearby search and the JSON search endpoint
4. Renter screens
5. Owner screens, account deletion and legal pages
6. Admin panel, moderation, expiry and cleanup jobs
7. PWA, caching, load test and performance fixes
8. Security checks, backups, Kamal configuration and README

## Done means

- A fresh clone runs by following the README.
- Tests pass and cover sign-in, permissions, photo upload, nearby search, pagination, expiry, admin roles, account deletion, and hidden phone numbers and exact locations.
- Tests prove that a cached public page contains no cookies, CSRF token or personal details, and that Nepali and English pages never mix.
- Brakeman and bundler-audit have no unresolved serious warnings.
- You have opened the app at phone size, posted a listing with photos, found it in a nearby search, and moderated a report. You have fixed any problems you found.
- You finish by telling me what I must set up myself (domain, R2, SMS account, map tile provider, server) and anything you could not test.
