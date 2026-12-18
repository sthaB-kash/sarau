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
| 7. PWA, caching, load test, performance fixes | `phase-7-pwa-performance` | Not started |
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

## Checks run (phase 6 branch)

- 178 tests, 871 assertions, 0 failures. RuboCop clean. bundler-audit and importmap audit clean.
- Brakeman: only the Ruby CVE above.
- Development server, checked over curl: the public pages send no cookie and no CSRF token and are publicly
  cacheable; personal parts are `private, no-store`; the listing page has no phone number or exact
  coordinates; every `/admin` page, Mission Control included, returns 200 for an admin.

## Untested

- **Nothing has been looked at in a real browser.** I couldn't download a headless browser here, so layout,
  the photo picker, the map and the gallery have only been checked through HTML and tests. Please click
  through on a phone.
- No JavaScript unit tests: Node here is too old for Vitest. The Stimulus controllers (photo picker with
  compression, map, near me, share) are covered only indirectly by the server tests.
- Opening Mission Control as an admin works in development but is not covered by an automated test (tests use
  the in-memory job adapter).
- Expiry reminder SMS: tested as enqueued jobs only, and off by default (`EXPIRY_REMINDERS=true` turns them on).

- Real SMS delivery through Sparrow: it needs an account and credentials, and the brief says not to send real SMS.
- The admin alert email when the SMS budget runs out: tested only as an enqueued job, with no SMTP server.
