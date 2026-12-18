# frozen_string_literal: true

# Load testing with realistic data. Never against a real database: the seed
# task refuses to run when listings from real users exist.
#
#   bin/rails perf:seed               # 100,000 listings (COUNT=50000 for fewer)
#   bin/rails perf:explain            # EXPLAIN ANALYZE of the main search queries
#   ruby script/load_test.rb http://localhost:3000
namespace :perf do
  desc "Insert fake owners and listings for load testing (COUNT, default 100000)"
  task seed: :environment do
    count = Integer(ENV.fetch("COUNT", 100_000))
    owners = [ count / 50, 10 ].max
    real = Listing.joins(:user).where.not("users.name LIKE 'Perf owner %'").count
    abort "Refusing: this database has #{real} real listings. Use an empty database for load tests." if real > 50

    Area.load_defaults
    started = Time.current
    conn = ActiveRecord::Base.connection

    # Fake numbers in the 97 range, used only by this task.
    conn.execute(<<~SQL)
      INSERT INTO users (phone, name, role, locale, listing_limit, created_at, updated_at)
      SELECT '+97797' || lpad(g::text, 8, '0'), 'Perf owner ' || g, 'user', 'ne', 1000, now(), now()
      FROM generate_series(1, #{owners}) AS g
      ON CONFLICT (phone) DO NOTHING
    SQL

    # Pins scatter up to 2.5 km around an area centre; the public point is
    # 100–150 m away in a random direction, as for real listings.
    conn.execute(<<~SQL)
      WITH seeded_areas AS (
        SELECT id, center, row_number() OVER (ORDER BY id) - 1 AS idx, count(*) OVER () AS total FROM areas
      ), owners AS (
        SELECT id, row_number() OVER (ORDER BY id) - 1 AS idx, count(*) OVER () AS total
        FROM users WHERE name LIKE 'Perf owner %'
      ), rows AS (
        SELECT g,
               (ARRAY['room','room','room','flat','flat','apartment','house','shop','land','building'])[1 + floor(random() * 10)::int] AS kind,
               CASE WHEN random() < 0.9 THEN 'rent' ELSE 'sale' END AS purpose,
               CASE WHEN random() < 0.8 THEN 'owner' ELSE 'broker' END AS poster_type,
               random() AS state_roll,
               now() - (random() * interval '29 days') AS published_at
        FROM generate_series(1, #{count}) AS g
      )
      INSERT INTO listings (user_id, area_id, kind, purpose, poster_type, status, title, description, price_npr,
                            bedrooms, amenities, location, public_location, published_at, expires_at, created_at, updated_at)
      SELECT o.id, a.id, r.kind, r.purpose, r.poster_type,
             CASE WHEN r.state_roll < 0.85 THEN 'active' WHEN r.state_roll < 0.9 THEN 'taken'
                  WHEN r.state_roll < 0.95 THEN 'expired' ELSE 'hidden' END,
             initcap(r.kind) || ' for ' || r.purpose || ' #' || r.g,
             'Load-test listing. Not a real place.',
             CASE WHEN r.purpose = 'sale' THEN (2000000 + floor(random() * 48000000))::bigint
                  WHEN r.kind = 'room' THEN (3000 + floor(random() * 17) * 1000)::bigint
                  WHEN r.kind IN ('flat', 'apartment') THEN (12000 + floor(random() * 48) * 1000)::bigint
                  ELSE (25000 + floor(random() * 150) * 1000)::bigint END,
             CASE WHEN r.kind IN ('flat', 'apartment', 'house') THEN 1 + floor(random() * 4)::int END,
             CASE floor(random() * 4)::int WHEN 0 THEN ARRAY['water', 'wifi'] WHEN 1 THEN ARRAY['car_parking']
                  WHEN 2 THEN ARRAY['water', 'bike_parking', 'furnished'] ELSE ARRAY[]::varchar[] END,
             p.location,
             ST_Project(p.location, 100 + random() * 50, random() * 2 * pi()),
             r.published_at,
             CASE WHEN r.state_roll >= 0.9 AND r.state_roll < 0.95 THEN now() - interval '1 day' ELSE r.published_at + interval '30 days' END,
             r.published_at, r.published_at
      FROM rows r
      JOIN seeded_areas a ON a.idx = r.g % a.total
      JOIN owners o ON o.idx = r.g % o.total
      CROSS JOIN LATERAL (SELECT ST_Project(a.center, sqrt(random()) * 2500, random() * 2 * pi()) AS location) p
    SQL

    conn.execute("ANALYZE listings; ANALYZE users;")
    puts "Inserted #{count} listings for #{owners} owners in #{(Time.current - started).round(1)} s. " \
         "#{PublicListing.count} are in search."
  end

  desc "Remove everything perf:seed inserted"
  task unseed: :environment do
    owner_ids = User.where("name LIKE 'Perf owner %'").select(:id)
    deleted = Listing.where(user_id: owner_ids).delete_all
    User.where("name LIKE 'Perf owner %'").delete_all
    puts "Deleted #{deleted} listings."
  end

  desc "EXPLAIN ANALYZE the main search queries"
  task explain: :environment do
    origin = { lat: 27.6915, lng: 85.3420 }
    searches = {
      "near me, 3 km, nearest" => ListingSearch.new(**origin, radius_km: 3),
      "near me, 10 km, rooms under 10k, cheapest" => ListingSearch.new(**origin, radius_km: 10, kinds: %w[room], max_price: 10_000, sort: "cheapest"),
      "area, newest" => ListingSearch.new(area: "baneshwor", sort: "newest"),
      "area, owners only, flats" => ListingSearch.new(area: "patan", kinds: %w[flat], owners_only: "1")
    }
    searches.each do |name, search|
      puts "\n== #{name}"
      puts ActiveRecord::Base.connection.select_values("EXPLAIN (ANALYZE, BUFFERS) #{search.relation.to_sql}")
    end
  end
end
