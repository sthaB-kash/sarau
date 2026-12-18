# Same columns, faster plan. The area names and cover photo were joined for
# every matching listing before sorting, so a near-me search over 18,000
# matches ran 18,000 photo lookups to return 21 rows. As scalar subqueries in
# the select list, PostgreSQL computes them after ORDER BY ... LIMIT, for the
# returned rows only. Measured on 100,000 listings: see PROGRESS.md.
class PostponePublicListingLookups < ActiveRecord::Migration[8.1]
  COLUMNS = <<~SQL
    listings.id,
    listings.kind,
    listings.purpose,
    listings.poster_type,
    listings.title,
    listings.price_npr,
    listings.bedrooms,
    listings.size_aana,
    listings.amenities,
    listings.public_location,
    listings.published_at,
    listings.expires_at,
    listings.updated_at,
    listings.area_id,
  SQL

  def up
    execute <<~SQL
      CREATE OR REPLACE VIEW public_listings AS
      SELECT
        #{COLUMNS}
        (SELECT areas.slug FROM areas WHERE areas.id = listings.area_id) AS area_slug,
        (SELECT areas.name_en FROM areas WHERE areas.id = listings.area_id) AS area_name_en,
        (SELECT areas.name_ne FROM areas WHERE areas.id = listings.area_id) AS area_name_ne,
        (SELECT photos.storage_key FROM photos
          WHERE photos.listing_id = listings.id AND photos.status = 'ready'
          ORDER BY photos.position, photos.id LIMIT 1) AS cover_storage_key,
        (SELECT photos.placeholder FROM photos
          WHERE photos.listing_id = listings.id AND photos.status = 'ready'
          ORDER BY photos.position, photos.id LIMIT 1) AS cover_placeholder
      FROM listings
      WHERE listings.status = 'active' AND listings.expires_at > now();
    SQL
  end

  def down
    execute <<~SQL
      CREATE OR REPLACE VIEW public_listings AS
      SELECT
        #{COLUMNS}
        areas.slug AS area_slug,
        areas.name_en AS area_name_en,
        areas.name_ne AS area_name_ne,
        cover.storage_key AS cover_storage_key,
        cover.placeholder AS cover_placeholder
      FROM listings
      JOIN areas ON areas.id = listings.area_id
      LEFT JOIN LATERAL (
        SELECT photos.storage_key, photos.placeholder
        FROM photos
        WHERE photos.listing_id = listings.id AND photos.status = 'ready'
        ORDER BY photos.position, photos.id
        LIMIT 1
      ) cover ON true
      WHERE listings.status = 'active' AND listings.expires_at > now();
    SQL
  end
end
