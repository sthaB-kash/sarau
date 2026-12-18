# Users sign in with a Nepali mobile number and an SMS code; there are no passwords.
class CreateAccounts < ActiveRecord::Migration[8.1]
  def change
    create_table :users do |t|
      t.string :phone, null: false, index: { unique: true }
      t.string :name
      t.string :role, null: false, default: "user"
      t.string :locale, null: false, default: "ne"
      t.integer :listing_limit, null: false, default: 10
      t.datetime :banned_at
      t.timestamps
    end
    add_check_constraint :users, "role IN ('user', 'moderator', 'admin')", name: "users_role_check"
    add_check_constraint :users, "locale IN ('ne', 'en')", name: "users_locale_check"

    # Only the SHA-256 digest of the cookie token is stored.
    create_table :sessions do |t|
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :token_digest, null: false, index: { unique: true }
      t.datetime :expires_at, null: false, index: true
      t.string :ip_address
      t.string :user_agent
      t.timestamps
    end

    # The phone and the code are stored only as keyed hashes (HMAC-SHA256).
    create_table :phone_verifications do |t|
      t.string :phone_digest, null: false
      t.string :code_digest, null: false
      t.datetime :expires_at, null: false
      t.integer :attempts, null: false, default: 0
      t.datetime :consumed_at
      t.timestamps
      t.index %i[phone_digest created_at]
    end

    # Daily counts for limits that must survive a cache clear: SMS sends per phone,
    # per IP and for the whole app, and contact reveals per user.
    create_table :usage_counters do |t|
      t.string :scope, null: false
      t.string :key_digest, null: false
      t.date :day, null: false
      t.integer :count, null: false, default: 0
      t.index %i[scope key_digest day], unique: true
      t.index :day
    end

    # Lets a ban outlive account deletion without keeping the phone number itself.
    create_table :banned_phones do |t|
      t.string :phone_digest, null: false, index: { unique: true }
      t.text :reason
      t.timestamps
    end
  end
end
