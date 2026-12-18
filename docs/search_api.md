# Search API: `GET /api/v1/search`

Public, read-only and identical for every caller: there are no cookies and no sign-in. Responses carry
`Cache-Control: public, max-age=45, s-maxage=60`, so the CDN can serve repeats. The endpoint allows 300 requests a
minute per IP.

The tests in `test/api_contract/` pin this format, so another implementation (a future Go service) can be checked
against it. See "Checking another server" below.

## Parameters

| Name | Type | Default | Notes |
|---|---|---|---|
| `purpose` | `rent` or `sale` | `rent` | Required in effect: rentals and sales are never mixed. Any other value returns 400. |
| `lat`, `lng` | float | none | Search origin. It is rounded to 3 decimals (about 100 m) before use, and must be inside the Kathmandu Valley. Clients should round before sending. |
| `area` | area slug | none | Uses the area's centre as the origin (`baneshwor`, `thamel`, …). It overrides `lat`/`lng`. |
| `radius_km` | 1, 3, 5 or 10 | 5 when there is an origin | Without an origin, the search covers the whole valley. |
| `kinds[]` | room, flat, apartment, house, building, shop, land | all | Unknown values are ignored. |
| `min_price`, `max_price` | integer NPR | none | Inclusive. |
| `amenities[]` | water, bike_parking, car_parking, wifi, attached_bathroom, kitchen, furnished, balcony, sunny, pets | none | A listing must have **all** of the given amenities. |
| `owners_only` | boolean | false | Leaves out listings posted by brokers. |
| `sort` | `nearest`, `newest` or `cheapest` | `nearest` with an origin, otherwise `newest` | `nearest` without an origin falls back to `newest`. |
| `cursor` | string | none | The `next_cursor` from the previous page. Opaque. A cursor that is invalid or from another sort order restarts at page 1. |
| `limit` | 1–50 | 20 | |

## Response

```json
{
  "data": [
    {
      "id": 123,
      "kind": "room",
      "purpose": "rent",
      "poster_type": "owner",
      "title": "Sunny room near Baneshwor Chowk",
      "price_npr": 12000,
      "bedrooms": null,
      "size_aana": null,
      "amenities": ["water", "wifi"],
      "area": { "slug": "baneshwor", "name_en": "Baneshwor", "name_ne": "बानेश्वर" },
      "location": { "lat": 27.6918, "lng": 85.3424 },
      "distance_m": 45,
      "published_at": "2026-12-17T10:00:00Z",
      "expires_at": "2027-01-16T10:00:00Z",
      "photo": {
        "placeholder": "data:image/webp;base64,…",
        "urls": { "400": "https://photos…/400.webp", "900": "…", "1600": "…" }
      },
      "urls": { "ne": "https://…/ne/listings/123", "en": "https://…/en/listings/123" }
    }
  ],
  "next_cursor": "WyJuZWFyZXN0Iiw0NS4xLDEyM10",
  "meta": {
    "purpose": "rent",
    "sort": "nearest",
    "radius_km": 5,
    "origin": { "lat": 27.692, "lng": 85.342 },
    "count": 1
  }
}
```

- `location` is the listing's **public point**: fixed, and 100–150 m from the real pin. The exact pin and the
  owner's phone number never appear in this API.
- `distance_m` (an integer, in metres, sphere distance) is `null` when there is no origin.
- `photo` is `null` when no photo has finished processing yet.
- `next_cursor` is `null` on the last page.
- With an origin and `sort=nearest`, results are ordered by distance, then by `id`. `newest` orders by
  `published_at` descending, then `id` descending. `cheapest` orders by `price_npr`, then `id`.

## Errors

`400` with `{ "error": "invalid_parameters", "details": { "purpose": ["is not included in the list"] } }` for a bad
`purpose`, `sort`, `radius_km` or `limit`, or for an origin outside the valley. `429` with
`{ "error": "rate_limited" }` when a caller exceeds the rate limit.

## Where the data comes from

`ListingSearch` reads only the `public_listings` view. The view holds active, unexpired listings and public fields
only. Rails is the only application that writes to the tables.

### A read-only database user for another service

```sql
CREATE ROLE sarau_search LOGIN PASSWORD 'choose-a-long-random-password';
GRANT CONNECT ON DATABASE sarau_production TO sarau_search;
GRANT USAGE ON SCHEMA public TO sarau_search;
GRANT SELECT ON public_listings TO sarau_search;
-- Nothing else: no tables, so no phone numbers or exact locations.
ALTER ROLE sarau_search SET default_transaction_read_only = on;
```

The view runs with its owner's rights, so `sarau_search` can read the view without access to `listings`, `photos` or
`areas`. Check it like this:

```sql
SET ROLE sarau_search;
SELECT count(*) FROM public_listings;   -- works
SELECT phone FROM users LIMIT 1;        -- ERROR: permission denied
```

## Checking another server

1. Load the test fixtures into a database: `RAILS_ENV=test bin/rails db:prepare db:fixtures:load`.
2. Point the other server at that database (`sarau_test`) and start it.
3. Run the contract tests against it: `SEARCH_API_URL=http://localhost:8080 bin/rails test test/api_contract`.

The fixtures use relative dates such as "1 day ago", so run step 3 soon after step 1. Expiry is checked against the
database clock.
