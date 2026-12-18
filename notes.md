# Sarau build notes

These are notes for you to read later. You asked me not to stop and wait for answers, so I made each decision myself
and wrote it down here, with the reason. Every one can be changed. `PROGRESS.md` shows the status of each phase.

## Needs your decision

1. **Ruby 3.3.6 has a critical CVE (CVE-2026-132825, remote code execution).** Brakeman fails `bin/ci` on it,
   and that is the only failing step. The brief pins the Ruby version that is in the repo, so I did not upgrade.
   Your rbenv's ruby-build (November 2024) does not know the fixed releases, so the upgrade needs:
   `git -C ~/.rbenv/plugins/ruby-build pull && rbenv install 3.3.14`, then change `.ruby-version` and
   `ARG RUBY_VERSION` in the `Dockerfile`, and run `bundle install`. I recommend doing it before you deploy.
   I did not add an ignore entry for it, because that would hide a real problem.

## How I worked

- I treated "start building my app… don't pause" as **"build all phases"**. The brief says to show the plan and wait
  for approval before phase 1. I skipped that wait because you told me to, and put the plan below instead.
- Each phase has its own branch, and each branch starts from the previous one:
  `phase-1-foundation` → `phase-2-photos` → `phase-3-listings-search` → `phase-4-renter-screens` →
  `phase-5-owner-screens` → `phase-6-admin` → `phase-7-pwa-performance` → `phase-8-security-deploy`.
  Nothing is committed to `main`, nothing is force-pushed and nothing is merged.
- Commits use your Git identity, from `git config`. They have no AI co-author line, because the rails-cto skill
  asks for none.
- Tests use plain Rails Minitest (`test "..." do`) with fixtures, not the Spec DSL and Fabrication that the
  rails-cto skill suggests. The brief asks for normal Rails conventions, and the brief wins.
- The UI is light only (clean white, indigo, marigold), with no dark mode. The rails-cto skill asks for dark mode,
  but the brief describes a white design.

## Plan (one line per phase)

1. Foundation: gems, `structure.sql`, all tables, `/ne` and `/en` URLs, the layout and design tokens, Mukta font,
   SMS sign-in, sessions, roles and the browser check.
2. Photos: an authenticated direct-upload endpoint, a private originals bucket and a public resized bucket, and a
   processing job on its own `photos` queue (2 threads).
3. Listings: posting, the shifted public point, the `public_listings` view, `ListingSearch` with cursor pagination,
   and `/api/v1/search` with contract tests.
4. Renter screens: search, filters, list and map views, detail page, save, share, report and contact reveal.
5. Owner screens: my listings, edit, mark as taken, renew, account page, account deletion, and the Terms, Privacy
   and Safety pages.
6. Admin: Administrate, the moderation page, dashboard, Mission Control Jobs, audit log, and the expiry, reminder
   and cleanup jobs.
7. PWA, caching (Solid Cache plus CDN headers), the 100k seed, load test and `EXPLAIN ANALYZE` fixes.
8. Brakeman and bundler-audit, backups, Kamal, PostgreSQL tuning and the README.

## Data model

| Table | Key columns | Notes |
|---|---|---|
| users | phone (unique, `+97798…`), name, role (user/moderator/admin), listing_limit (10), banned_at | Phone is stored in plain text because owners must be callable. It is only revealed through `ContactReveal`. |
| sessions | user_id, token_digest (SHA-256, unique), expires_at, ip_address, user_agent | Cookie `_sarau_session_token`: httpOnly, SameSite=Lax, Secure in production. 60 days, or 12 hours for staff. |
| phone_verifications | phone_digest (HMAC), code_digest (HMAC), expires_at (+5 min), attempts (max 5), consumed_at | The code is never stored or logged in plain text. |
| usage_counters | scope, key_digest, day, count, unique(scope, key_digest, day) | Atomic `INSERT … ON CONFLICT DO UPDATE … RETURNING count`. Limits SMS per phone, per IP and globally, and contact reveals per user. Clearing the cache does not reset them. |
| areas | slug, name_en, name_ne, center (geography) | The 14 areas from the brief, loaded by seeds and fixtures. |
| listings | user_id, area_id, kind, purpose (rent/sale), title, description, price_npr (bigint), bedrooms, size_aana, amenities (text[]), poster_type (owner/broker), status (active/taken/expired/hidden), location (private, exact), public_location (shifted 100–150 m once, when the pin is set), published_at, expires_at, expiry_reminded_at | Partial GiST index on `public_location WHERE status = active`. |
| photos | user_id, listing_id (null until attached), position, status (pending/processing/ready/failed), storage_key, width, height, placeholder (tiny base64 WebP) | Has one `original` (Active Storage, private service). Resized files go to the public service at `<storage_key>/400.webp`, `/900.webp`, `/1600.webp` and `/og.jpg`. |
| favorites | user_id, listing_id | "Save" |
| reports | listing_id, reporter_id (nullable), reason, details, status (open/dismissed/actioned), resolved_by_id, resolved_at | |
| contact_reveals | user_id, listing_id, created_at | |
| admin_actions | actor_id, actor_label, action, target_type, target_id, reason, metadata (jsonb) | Append-only. The model is read-only after create, and a database trigger blocks UPDATE and DELETE. |
| banned_phones | phone_digest, reason | A banned user who deletes their account cannot sign up again with the same number. |
| view `public_listings` | public fields only, plus area names and cover photo key | No phone, no user_id and no exact location. `ListingSearch` reads only from this view. |

## Gems added

- `pundit` 2.5: no Rails dependency constraints.
- `administrate` 1.0: allows actionpack < 9.0, so it supports Rails 8.1. It brings in `kaminari`.
- `mission_control-jobs` 1.3: supports Rails ≥ 7.1.
- `rgeo` and `rgeo-activerecord` come with `activerecord-postgis-adapter`.
- Request throttling uses Rails' built-in `rate_limit`, which stores its counts in Solid Cache, so there is no
  rack-attack.

## Decisions (small and medium)

_Added as I go; the newest are at the bottom._

- **Default language**: Nepali. `/` redirects to `/ne`, or to `/en` if the browser's `Accept-Language` prefers
  English or the visitor picked English before. That redirect is never cached.
- **Admin sign-in "fresh SMS code"**: an SMS code is the only way to sign in, so every staff session starts from a
  fresh code. Staff sessions expire after 12 hours, and admin pages also refuse staff sessions older than 12 hours.
- **First admin**: when someone signs in with a number listed in `ADMIN_PHONES`, they are promoted to admin
  automatically, and the promotion is recorded in the audit log as "system". `bin/rails admins:bootstrap` does the
  same for users who already exist.
- **Admin area language**: English only, at `/admin`, with no locale in the URL. It is never cached.
- **libvips on your machine**: it is not installed, and I have no sudo. I tested with a local copy extracted from
  the Ubuntu `.deb` packages and pointed `LD_LIBRARY_PATH` at it. **Please run
  `sudo apt install libvips42t64`.** The Dockerfile and CI already install libvips.
- **Solid Cable removed**: Sarau has no live updates, so the cable database and its connections are gone.
  `config/cable.yml` explains how to bring it back.
- **Listing and report states are string enums** (`status`), not separate state records as the rails-cto skill
  prefers. It is simpler, and the `public_listings` view and the Go service can filter on one column. Who did what
  and why is in `admin_actions`.
- **Seeds and CI**: `admin_actions` blocks row-level UPDATE and DELETE but allows TRUNCATE, so
  `db:seed:replant` in `bin/ci` still works. Normal app code cannot truncate.
- **Counters and the query cache**: the atomic counter upsert runs `uncached`, because Rails' query cache
  replayed the first result and limits never triggered. There is a test for it.
- **Sign-in code for an existing user**: it uses `find_or_create_by!`. `create_or_find_by!` ran the uniqueness
  validation first and raised for every returning user. Tests cover this.
- **SMS text**: one language per message, chosen by the page the person signed in from.
- **The phone number is kept between the two sign-in steps** in the encrypted Rails session cookie. That is fine,
  because sign-in pages are never cached.
- **A server was already running on port 3000** (pid 31112) when I started. I did not touch it and ran my own on
  port 3055 for checks.

### Phases 4 to 6

- **Commit messages.** As you asked, every commit now starts with feat:, fix:, docs:, chore: or test:. I
  reworded the earlier commits on the unmerged branches the same way. Only the messages changed: the
  content and branch layout are the same, and nothing was pushed.
- **Personal parts of public pages** (save, contact, report) load in a lazy Turbo Frame from a
  `private, no-store` URL. That is what lets the listing and search pages be cached by the CDN for everyone.
- **The header account link** always points to `/account`. Visitors who aren't signed in are sent to sign
  in from there, so cached pages stay the same for everyone.
- **Flash messages** after posting or editing now show on My listings, which is private. Public pages
  can't show a flash because they don't read the session.
- **Contact limit:** 30 different listings a day. Opening the same listing again on the same day doesn't count.
- **Reports** keep a JSON snapshot of the listing, so they still make sense after the owner deletes it.
  A second report from the same person updates their open one, and each user can file 10 a day.
- **Account deletion** removes listings, photos (and their files), sessions, saved listings, sign-in
  codes and the phone number. Reports and the audit log stay, with the user's name removed. A banned
  user's number stays blocked as a digest.
- **Owner actions on someone else's listing return 404, not 403**, so nobody can tell which listing ids exist.
- **Hidden listings** can't be renewed or edited by the owner. Only a moderator can restore them.
- **Legal pages** have one template per language, and each is marked as a draft for a lawyer to review.
  I wrote them from the brief and common Nepali rental practice (booking-fee scams, lalpurja,
  citizenship card). They are not legal advice.
- **The admin area is English only.** It answers 404 to everyone who isn't staff and needs an SMS
  sign-in from the last 12 hours. It is never cached.
- **Roles:** moderators get the moderation queue, listings, reports and listing limits. Admins also get
  users, bans, role changes, the audit log, the stats dashboard and failed jobs.
- **Every moderation action needs a reason** and writes the audit log in the same transaction.
  Administrate is read-only, except for user roles, which go through the same audited method.
- **Banning** hides the user's active and expired listings, closes reports on them, signs them out
  everywhere and blocks the number. Unbanning leaves the listings hidden, so a moderator restores
  them one by one.
- **The dashboard** counts by day in Nepal time and is cached for 10 minutes. The SMS-today number is
  live, and it turns red at 80% of the budget.
- **Expiry reminders are off by default**, because every SMS costs money. When on, they never use the
  last 20% of the daily SMS budget, so sign-in codes always get through.
- **Data retention:** sessions are deleted when they expire, sign-in codes after a day, counters after
  30 days and contact reveals after 90 days. I picked these as sensible defaults; change them in
  `DataCleanupJob` if you want.

### Phase 7

- **Found a production boot bug while load testing:** `aws-sdk-s3` was missing, and production failed
  at boot with "Missing service adapter for S3". It's fixed and committed on its own.
- **The load test runs production mode locally** against separate databases (`sarau_perf`,
  `sarau_production_cache`, `sarau_production_queue`), so your development data wasn't touched.
  You can drop them with `dropdb`.
- **No load-testing tool** (ab, wrk, k6) is installed here, so `script/load_test.rb` is a small Ruby one.
- **Search ordering for "nearest"** is now by distance only, so PostgreSQL can walk the index
  nearest-first. Public points are randomly shifted, so two listings at exactly the same distance
  don't happen in practice. The page cursor still carries the id.
- **JIT is off** in `config/database.yml` for every app connection. This is the usual setting for
  short web queries.
- **The service worker caches only pages the server marked `public`**, and never Turbo Frame
  responses, so one person's saved items or revealed numbers can never be shown from the cache.
- **App icon:** a simple marigold house on the indigo brand colour, generated as PNG without image
  tools. Swap in a designed logo when you have one.

