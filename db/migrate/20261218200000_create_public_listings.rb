# The only thing public search reads. It holds active, unexpired listings and
# public fields only: no phone numbers, no owner, no exact location. A future Go
# search service can be given read access to this view alone (see README).
class CreatePublicListings < ActiveRecord::Migration[8.1]
  def up
    execute <<~SQL
      CREATE VIEW public_listings AS
      SELECT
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

    # Indexes for the three sort orders, limited to active listings like the GiST one.
    add_index :listings, %i[purpose published_at id], order: { published_at: :desc, id: :desc },
              where: "status = 'active'", name: "index_listings_active_newest"
    add_index :listings, %i[purpose price_npr id], where: "status = 'active'", name: "index_listings_active_cheapest"
  end

  def down
    remove_index :listings, name: "index_listings_active_cheapest"
    remove_index :listings, name: "index_listings_active_newest"
    execute "DROP VIEW public_listings"
  end
end
