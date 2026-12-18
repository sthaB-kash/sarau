# Listings, their photos and what renters do with them. Enum-like columns are
# strings with CHECK constraints so the public_listings view and the JSON API are
# readable without a lookup table.
class CreateListings < ActiveRecord::Migration[8.1]
  def change
    create_table :areas do |t|
      t.string :slug, null: false, index: { unique: true }
      t.string :name_en, null: false
      t.string :name_ne, null: false
      t.st_point :center, geographic: true, null: false
      t.integer :position, null: false, default: 0
      t.timestamps
    end

    create_table :listings do |t|
      t.references :user, null: false, foreign_key: true
      t.references :area, null: false, foreign_key: true
      t.string :kind, null: false
      t.string :purpose, null: false, default: "rent"
      t.string :poster_type, null: false
      t.string :status, null: false, default: "active"
      t.string :title, null: false
      t.text :description
      t.bigint :price_npr, null: false
      t.integer :bedrooms
      t.decimal :size_aana, precision: 8, scale: 2
      t.string :amenities, array: true, null: false, default: []
      # Exact pin: private, revealed only with the owner's contact.
      t.st_point :location, geographic: true, null: false
      # Fixed point 100-150 m away, chosen once when the pin is set. Used by public
      # search, map and distance.
      t.st_point :public_location, geographic: true, null: false
      t.datetime :published_at, null: false
      t.datetime :expires_at, null: false
      t.datetime :expiry_reminded_at
      t.timestamps
    end
    add_check_constraint :listings, "kind IN ('room', 'flat', 'apartment', 'house', 'building', 'shop', 'land')", name: "listings_kind_check"
    add_check_constraint :listings, "purpose IN ('rent', 'sale')", name: "listings_purpose_check"
    add_check_constraint :listings, "poster_type IN ('owner', 'broker')", name: "listings_poster_type_check"
    add_check_constraint :listings, "status IN ('active', 'taken', 'expired', 'hidden')", name: "listings_status_check"
    add_check_constraint :listings, "price_npr > 0", name: "listings_price_check"
    add_index :listings, :public_location, using: :gist, where: "status = 'active'", name: "index_listings_active_on_public_location"
    add_index :listings, :expires_at, where: "status = 'active'", name: "index_listings_active_on_expires_at"

    create_table :photos do |t|
      t.references :user, null: false, foreign_key: true
      t.references :listing, foreign_key: true, index: false
      t.integer :position, null: false, default: 0
      t.string :status, null: false, default: "pending"
      # Resized files live at "<storage_key>/<width>.webp" in the public bucket.
      t.string :storage_key, null: false, index: { unique: true }
      t.integer :width
      t.integer :height
      # A tiny blurred WebP as a data URI, shown while the real photo loads.
      t.text :placeholder
      t.timestamps
      t.index %i[listing_id position]
      t.index :created_at, where: "listing_id IS NULL", name: "index_photos_unattached_on_created_at"
    end
    add_check_constraint :photos, "status IN ('pending', 'processing', 'ready', 'failed')", name: "photos_status_check"

    create_table :favorites do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :listing, null: false, foreign_key: { on_delete: :cascade }
      t.timestamps
      t.index %i[user_id listing_id], unique: true
    end

    create_table :contact_reveals do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.references :listing, null: false, foreign_key: { on_delete: :cascade }
      t.timestamps
      t.index %i[user_id created_at]
    end

    # Reports outlive the listing and the reporter as abuse records, so both
    # references are nullified on delete and a small snapshot is kept.
    create_table :reports do |t|
      t.references :listing, foreign_key: { on_delete: :nullify }
      t.references :reporter, foreign_key: { to_table: :users, on_delete: :nullify }
      t.references :resolved_by, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :reason, null: false
      t.text :details
      t.string :status, null: false, default: "open"
      t.jsonb :listing_snapshot, null: false, default: {}
      t.datetime :resolved_at
      t.timestamps
      t.index %i[status created_at]
    end
    add_check_constraint :reports, "status IN ('open', 'dismissed', 'actioned')", name: "reports_status_check"
  end
end
