<img src="public/logo.svg" alt="" width="96" height="96">

# Sarau सरौं

Rooms, flats, houses, shops and land for rent or sale in the Kathmandu Valley, straight from the
owner. Nepali first, English second, built for phones on slow connections.

Rails 8.1, PostgreSQL 16 with PostGIS, Hotwire, Tailwind, Solid Queue and Solid Cache. There is no
Redis and no Node build. Deployed with Kamal to one server.

- How far along each phase is: [PROGRESS.md](PROGRESS.md)
- Decisions, and the questions waiting for you: [notes.md](notes.md)
- The JSON search API: [docs/search_api.md](docs/search_api.md)

## Running it locally

You need:

- Ruby (see `.ruby-version`). **Upgrade to Ruby 3.3.14 or later**: 3.3.6 has a critical CVE that
  Brakeman reports.
- PostgreSQL 16 with PostGIS 3.4
- libvips for photo processing: `sudo apt install libvips42t64` (or `brew install vips`)

```sh
cp .env.example .env    # then set your database user and your phone in ADMIN_PHONES
bin/setup               # installs gems, creates the databases and loads the areas
bin/dev                 # web server, Tailwind watcher and the job worker
```

Open http://localhost:3000. Sign in with any Nepali mobile number; in development the SMS code is
printed in the `bin/dev` output instead of being sent.

## Tests and checks

```sh
bundle exec rspec       # specs (spec/): write all new tests here, in RSpec
bin/rails test          # the older Minitest suite (test/)
bin/ci                  # RuboCop, Brakeman, bundler-audit, importmap audit and the tests
```

- `PARALLEL_WORKERS=1 bin/rails test` runs the tests in one process, which is easier to debug.
- The photo tests need libvips.
- The backup tests run the real `pg_dump` and `pg_restore`.
- `SEARCH_API_URL=http://host:port bin/rails test test/api_contract` checks another server
  (for example a future Go search service) against the same JSON contract.

## How it fits together

- **Public pages are the same for everyone.**
  - Home, search, listing and legal pages set no cookie and carry no CSRF token, so the CDN can
    cache them for 60 seconds.
  - Anything personal (save, contact, report) loads in a lazy Turbo Frame from a
    `private, no-store` URL.
- **Owners' privacy.**
  - Search and maps show a point 100 to 150 m away from the house.
  - The phone number and the exact pin appear only to signed-in users who ask, up to 30
    listings a day.
  - Photos lose all EXIF and GPS data before anyone can see them.
- **Search** reads only the `public_listings` view, which holds live listings and public fields
  only.
  - It pages with keyset cursors, never OFFSET.
  - Results are cached for 45 seconds, with coordinates rounded to about 100 m.
- **Photos.**
  1. Phones shrink a photo before upload and send it straight to a private R2 bucket.
  2. A job writes 400, 900 and 1600 px WebP versions, a preview image and a placeholder to the
     public bucket.
  3. The job then deletes the original.
- **Sign-in** is by SMS code.
  - Codes and phone numbers are stored only as keyed digests.
  - There are limits per phone, per IP and for the whole app each day.
- **Admin** is at `/admin`.
  - Moderators handle reports and listings; admins also handle users, bans, stats and failed jobs.
  - Every action needs a reason and goes to an append-only audit log.

## Configuration

Production settings come from the environment (`config/deploy.yml` and `.kamal/secrets`).

| Variable | What it is |
|---|---|
| `APP_HOST` | Your domain, for example `sarau.com.np`. Only this host (and www) is answered. |
| `RAILS_MASTER_KEY` | From `config/master.key`. Keep it out of git. |
| `SARAU_DATABASE_PASSWORD` | Password for the `sarau` database user. |
| `R2_ENDPOINT`, `R2_ACCESS_KEY_ID`, `R2_SECRET_ACCESS_KEY` | Cloudflare R2 API token (Object Read & Write on the three buckets). |
| `R2_ORIGINALS_BUCKET`, `R2_PUBLIC_BUCKET`, `R2_BACKUPS_BUCKET` | Bucket names. The defaults are `sarau-originals`, `sarau-photos` and `sarau-backups`. |
| `PHOTOS_PUBLIC_URL` | The public custom domain of the photos bucket, for example `https://photos.sarau.com.np`. |
| `SPARROW_SMS_TOKEN`, `SPARROW_SMS_FROM` | Sparrow SMS account. |
| `SMS_DAILY_LIMIT` | The most SMS the app sends in a day, 1000 by default. Admins are emailed when it runs out. |
| `ADMIN_PHONES` | Comma-separated numbers that become admins when they sign in. |
| `ADMIN_ALERT_EMAILS`, `MAIL_FROM` | Who gets operational alerts, and the sender address. |
| `MAP_TILE_URL`, `MAP_TILE_ATTRIBUTION` | Map tile provider for the search map and the pin picker (Leaflet). The public OpenStreetMap server must not be used in production. |
| `GOOGLE_MAPS_EMBED_KEY` | Google Maps Embed API key for the map on a listing page (the `rails_google_map` gem). Free to use. Without it, Google's unofficial keyless embed is used. |
| `EXPIRY_REMINDERS` | `true` turns on reminder SMS 3 days before a listing expires. Off by default. |
| `WEB_CONCURRENCY`, `RAILS_MAX_THREADS`, `JOB_THREADS` | Puma processes, threads per process, and job threads. |
| `DB_STATEMENT_TIMEOUT` | Longest a single query may run, 15s by default. |
| `CSP_REPORT_ONLY` | `true` reports Content Security Policy violations instead of blocking them. |

## Deploying

### What you need to set up first

1. **A server.** 2 CPUs, 4 GB RAM and an SSD, running Ubuntu 24.04 with SSH access.
   `config/deploy.yml` is sized for exactly this.
2. **A domain on Cloudflare.**
   - Point `APP_HOST` at the server (proxied).
   - Use SSL mode **Full (strict)**. kamal-proxy gets a Let's Encrypt certificate.
3. **Cloudflare R2.** Create three buckets:
   - `sarau-originals`: private, holds uploads waiting for processing.
   - `sarau-photos`: public through a custom domain, which you then use as `PHOTOS_PUBLIC_URL`.
   - `sarau-backups`: private.

   Then create an API token with Object Read & Write on those three buckets.
4. **CORS on `sarau-originals`**, so phones can upload directly. Set the policy to:

   ```json
   [{
     "AllowedOrigins": ["https://<app-host>"],
     "AllowedMethods": ["PUT"],
     "AllowedHeaders": ["Content-Type", "Content-MD5", "Content-Disposition"],
     "MaxAgeSeconds": 3600
   }]
   ```

5. **Sparrow SMS.** Get an account, a token and an approved sender identity.
6. **A map tile provider** (for example MapTiler or Stadia Maps). Put its URL template in
   `MAP_TILE_URL` and its credit line in `MAP_TILE_ATTRIBUTION`.
7. **A Google Maps Embed API key**, for the map on a listing page. In the Google Cloud console,
   enable the Maps Embed API, create a key and restrict it to your domain (it reaches the browser
   in the map's URL). Put it in `GOOGLE_MAPS_EMBED_KEY`.
8. **A container registry account.** Docker Hub works.

### First deploy

1. Replace every `<...>` in `config/deploy.yml`.
2. Put the secrets in your shell or a password manager. `.kamal/secrets` lists them and contains
   no values.
3. Run:

   ```sh
   bin/kamal setup                                 # installs Docker, starts PostgreSQL, deploys
   bin/kamal app exec "bin/rails db:seed"          # loads the 14 areas
   ```

4. Sign in with a number from `ADMIN_PHONES`. It becomes an admin.

Later deploys are just `bin/kamal deploy`.

### Database connections

Each process keeps up to `RAILS_MAX_THREADS + 1` (4) connections to each database it uses: main,
cache and queue. Connections open only when used, so these are ceilings.

| Process | Count | Connections each | Total |
|---|---|---|---|
| Puma | 2 processes × 3 threads | 4 + 4 + 4 | 24 |
| Solid Queue SMS/default worker | 3 threads | 4 + 4 + 4 | 12 |
| Solid Queue photos worker | 2 threads | 4 + 4 + 4 | 12 |
| Solid Queue supervisor, dispatcher, scheduler | 3 | about 2 | 6 |
| Backups, console, migrations | | | about 5 |
| **Total** | | | **about 59** |

`max_connections` is 80 (`config/postgres/sarau.conf`), which leaves room for a deploy, when old
and new containers overlap. If you add Puma processes or threads, redo this sum first.

### PostgreSQL settings

`config/postgres/sarau.conf` is tuned for this server:

- 512 MB `shared_buffers` inside a 1.5 GB container limit, and `effective_cache_size` of 2 GB
- one parallel worker per query
- SSD costs
- JIT off
- slow-query logging from 500 ms

## Backups

- `DatabaseBackupJob` runs every night at 03:30 Nepal time. It saves a `pg_dump` of the main
  database to `sarau-backups` and keeps 14 days.
- `DatabaseRestoreCheckJob` runs every Sunday. It restores the newest backup into a scratch
  database, checks the listings, users and the public view, and drops it.
- Both show in `/admin/jobs` if they fail.
- The cache and queue databases are not backed up. They hold nothing that can't be rebuilt.

Run either by hand:

```sh
bin/kamal backup
bin/kamal restore-check
```

**Restoring for real** (this replaces the live data):

1. Download a dump from R2 (`postgres/sarau_production-YYYY-MM-DD.dump`).
2. Stop the app: `bin/kamal app stop`.
3. Load the dump:

   ```sh
   pg_restore --clean --if-exists --no-owner --dbname sarau_production <file>
   ```

   Run it inside the database container: `bin/kamal accessory exec db --interactive bash`.
4. Start the app again: `bin/kamal app boot`.

## Performance

```sh
bin/rails perf:seed        # 100,000 fake listings, only into an empty database
bin/rails perf:explain     # EXPLAIN ANALYZE of the main searches
ruby script/load_test.rb http://localhost:3000 60 8
```

Results and the query fixes they led to are in [PROGRESS.md](PROGRESS.md).

## Security

- **Content Security Policy:** our own scripts and styles only, with nonces for the two inline
  blocks. Images may also come from the photo CDN and the tile server, and uploads go to R2.
- **Headers and SSL:**
  - HTTPS with HSTS
  - host checking against `APP_HOST`
  - a strict `Permissions-Policy` (location and camera only)
- **Logs and storage:**
  - Phone numbers, codes and report text are filtered from logs.
  - Sign-in codes and phone lookups are keyed digests.
  - Session cookies hold a token whose SHA-256 is stored.
- **Admin:** reachable only by staff who signed in with an SMS code within the last 12 hours.
  Everyone else gets a 404.
