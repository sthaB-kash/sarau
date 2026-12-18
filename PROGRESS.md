# Progress

Decisions, reasons and questions are in [notes.md](notes.md). This file tracks the status of each phase.

| Phase | Branch | Status |
|---|---|---|
| 1. Data model, structure.sql, bilingual URLs and layout, SMS sign-in, sessions, roles | `phase-1-foundation` | Done ¹ |
| 2. Photo upload and processing | `phase-2-photos` | Not started |
| 3. Creating listings, nearby search, JSON search endpoint | `phase-3-listings-search` | Not started |
| 4. Renter screens | `phase-4-renter-screens` | Not started |
| 5. Owner screens, account deletion, legal pages | `phase-5-owner-screens` | Not started |
| 6. Admin panel, moderation, expiry and cleanup jobs | `phase-6-admin` | Not started |
| 7. PWA, caching, load test, performance fixes | `phase-7-pwa-performance` | Not started |
| 8. Security checks, backups, Kamal, README | `phase-8-security-deploy` | Not started |

¹ Every `bin/ci` step passes except Brakeman, which reports a critical CVE in Ruby 3.3.6 (CVE-2026-132825).
The fix is to upgrade Ruby, which is your call: see "Needs your decision" in notes.md.

## Phase 1: what to check

- `bin/setup`, then `bin/dev`, then open http://localhost:3000. It redirects to `/ne`.
- Sign in at `/ne/verification/new` with any 98XXXXXXXX number. The code is printed in the `bin/dev` terminal.
- Set `ADMIN_PHONES=98XXXXXXXX` in `.env` before signing in to become an admin.

## Untested

- Real SMS delivery through Sparrow: it needs an account and credentials, and the brief says not to send real SMS.
- The admin alert email when the SMS budget runs out: tested only as an enqueued job, with no SMTP server.
