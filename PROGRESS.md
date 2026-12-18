# Progress

Decisions, reasons and questions are in [notes.md](notes.md). This file tracks the status of each phase.

| Phase | Branch | Status |
|---|---|---|
| 1. Data model, structure.sql, bilingual URLs and layout, SMS sign-in, sessions, roles | `phase-1-foundation` | Done ¹ |
| 2. Photo upload and processing | `phase-2-photos` | Done ¹ |
| 3. Creating listings, nearby search, JSON search endpoint | `phase-3-listings-search` | Done ¹ |
| 4. Renter screens | `phase-4-renter-screens` | Done ¹ |
| 5. Owner screens, account deletion, legal pages | `phase-5-owner-screens` | Done ¹ |
| 6. Admin panel, moderation, expiry and cleanup jobs | `phase-6-admin` | Done ¹ |
| 7. PWA, caching, load test, performance fixes | `phase-7-pwa-performance` | Done ¹ |
| 8. Security checks, backups, Kamal, README | `phase-8-security-deploy` | Not started |

¹ On every branch, every `bin/ci` step passes except Brakeman, which reports a critical CVE in Ruby 3.3.6 (CVE-2026-132825).
The fix is to upgrade Ruby, which is your call: see "Needs your decision" in notes.md.

## Phase 1: what to check

- `bin/setup`, then `bin/dev`, then open http://localhost:3000. It redirects to `/ne`.
- Sign in at `/ne/verification/new` with any 98XXXXXXXX number. The code is printed in the `bin/dev` terminal.
- Set `ADMIN_PHONES=98XXXXXXXX` in `.env` before signing in to become an admin.

## Phases 2 to 6: what to check

- Photos need libvips: `sudo apt install libvips42t64`. It is not installed on this machine, so I ran the
  tests against a copy unpacked from the Ubuntu packages (`LD_LIBRARY_PATH`).
- Run `bin/jobs` next to `bin/dev` (or use `bin/dev`, which starts it). Photo processing and SMS run there.
- Post a listing at `/ne/listings/new`, then search at `/ne/search`: "near me" or an area, and list or map view.
- Open a listing while signed out: no phone number. Sign in and tap Contact: number, WhatsApp and exact pin.
- My listings and the account page are at `/ne/account`.
- `/admin` for staff (set `ADMIN_PHONES`). The moderation queue is at `/admin/moderation` and failed jobs at `/admin/jobs`.
- The Terms, Privacy and Safety pages are drafts and say so on the page. A lawyer must review them before launch.

## Checks run (phase 7 branch)

- 187 tests, 910 assertions, 0 failures. RuboCop clean. bundler-audit and importmap audit clean.
- Brakeman: only the Ruby CVE above.
- Development server, checked over curl: the public pages send no cookie and no CSRF token and are publicly
  cacheable; personal parts are `private, no-store`; the listing page has no phone number or exact
  coordinates; every `/admin` page, Mission Control included, returns 200 for an admin.

## Phase 7: load test results

Setup: Puma in production mode on this machine, pinned to **2 CPU cores** with `taskset` to match the
target server, with 2 workers × 3 threads. Database: 100,000 seeded listings, 85,000 of them live.
The load generator ran on other cores. There was **no CDN in front**, so Rails rendered every
public page; in production the CDN answers most of them.
Mix: 35% near-me searches at random points, 20% area searches, 30% listing pages, 10% JSON API, 5% home.

| Concurrent clients | Requests/s | p50 | p95 | p99 | Errors |
|---|---|---|---|---|---|
| 8 (60 s) | 272 | 28 ms | 55 ms | 74 ms | 0 |
| 16 (60 s, saturated) | 262 | 55 ms | 117 ms | 137 ms | 0 |

- At 16 clients the server is saturated: throughput stays flat and the extra time is queueing.
- About 1,290 API requests per run got 429. That is the API's limit of 300 requests a minute per IP
  doing its job, because the test comes from one IP. They aren't counted as errors.
- Memory: about 150 MB per Puma process.
- The slowest kind is near-me search, at p95 64 ms with 8 clients.

Query fixes, from `bin/rails perf:explain` (EXPLAIN ANALYZE, warm cache):

| Search | Before | After |
|---|---|---|
| Near me, 3 km, nearest | 125 ms | 0.3 ms |
| Near me, 10 km, rooms, cheapest | 40 ms | 0.2 ms |
| Area, newest | 204 ms | 0.3 ms |

Three changes made the difference: the view looks up area names and the cover photo only for the
returned rows; the radius filter no longer uses `ST_DWithin`, whose row estimate misled the planner;
and JIT is off. Details are in the `perf:` commit.

To repeat the test: `bin/rails perf:seed` on an **empty** database, start the server, then
`ruby script/load_test.rb http://localhost:3000 60 8`.

## Untested

- **Nothing has been looked at in a real browser.** I couldn't download a headless browser here, so layout,
  the photo picker, the map and the gallery have only been checked through HTML and tests. Please click
  through on a phone.
- No JavaScript unit tests: Node here is too old for Vitest. The Stimulus controllers (photo picker with
  compression, map, near me, share) are covered only indirectly by the server tests.
- Opening Mission Control as an admin works in development but is not covered by an automated test (tests use
  the in-memory job adapter).
- The service worker and installing the app: checked only by tests of the served files. Not tried
  in a real browser.
- Reek, Flog and Flay (the rails-cto static analysis step) are not installed, so they did not run.
  Add `reek`, `flog` and `flay` to the development group if you want that check.
- Expiry reminder SMS: tested as enqueued jobs only, and off by default (`EXPIRY_REMINDERS=true` turns them on).

- Real SMS delivery through Sparrow: it needs an account and credentials, and the brief says not to send real SMS.
- The admin alert email when the SMS budget runs out: tested only as an enqueued job, with no SMTP server.
