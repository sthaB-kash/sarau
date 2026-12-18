# frozen_string_literal: true

# Anyone who has signed in with their mobile number. Owners and renters are the
# same kind of user; staff have the moderator or admin role.
class User < ApplicationRecord
  enum :role, { user: "user", moderator: "moderator", admin: "admin" }, default: "user", validate: true

  has_many :sessions, dependent: :delete_all
  has_many :listings, dependent: :destroy
  has_many :photos, dependent: :destroy
  has_many :favorites, dependent: :delete_all
  has_many :favorite_listings, through: :favorites, source: :listing
  has_many :contact_reveals, dependent: :delete_all
  has_many :reports_filed, class_name: "Report", foreign_key: :reporter_id, inverse_of: :reporter, dependent: :nullify

  normalizes :phone, with: ->(phone) { PhoneNumber.normalize(phone) || phone }
  normalizes :name, with: ->(name) { name.squish.presence }

  validates :phone, presence: true, uniqueness: true, format: { with: /\A\+9779[678]\d{8}\z/ }
  validates :name, length: { maximum: 60 }
  validates :locale, inclusion: { in: %w[ne en] }
  validates :listing_limit, numericality: { only_integer: true, in: 0..500 }

  # Finds or creates the user who just proved they own +phone+. Numbers listed in
  # ADMIN_PHONES become admins, which is how the first admin is created.
  def self.sign_in_with(phone)
    user = find_or_create_by!(phone:)
    user.promote_from_admin_phones
    user
  end

  def self.admin_phones
    ENV.fetch("ADMIN_PHONES", "").split(",").filter_map { |phone| PhoneNumber.normalize(phone) }
  end

  def promote_from_admin_phones
    return if admin? || self.class.admin_phones.exclude?(phone)

    transaction do
      update!(role: :admin)
      AdminAction.record(actor: nil, action: "promote_admin", target: self, reason: "Listed in ADMIN_PHONES")
    end
  end

  # Deletes the account with its listings, photos (and their files), sessions,
  # saved listings and phone number. Kept, without the phone number: reports
  # they filed (reporter set to null), the audit log, and a digest of the number
  # if they were banned, so a ban cannot be dodged by deleting the account.
  def delete_account
    transaction do
      BannedPhone.ban(phone, reason: "Banned account deleted") if banned?
      PhoneVerification.for_phone(phone).delete_all
      destroy!
    end
  end

  # Blocks the user: hides their live listings, closes their open reports,
  # signs them out everywhere and remembers the number so they cannot sign up
  # again.
  def ban_by(admin, reason:)
    transaction do
      update!(banned_at: Time.current)
      BannedPhone.ban(phone, reason:)
      Report.open.where(listing_id: listings.select(:id))
            .update_all(status: "actioned", resolved_by_id: admin.id, resolved_at: Time.current)
      listings.where(status: %w[active expired]).update_all(status: "hidden", updated_at: Time.current)
      sessions.delete_all
      AdminAction.record(actor: admin, action: "ban_user", target: self, reason:)
    end
  end

  # Lets the user sign in again. Their listings stay hidden until a moderator
  # restores them one by one.
  def unban_by(admin, reason:)
    transaction do
      update!(banned_at: nil)
      BannedPhone.unban(phone)
      AdminAction.record(actor: admin, action: "unban_user", target: self, reason:)
    end
  end

  def change_listing_limit_by(moderator, limit:, reason:)
    transaction do
      previous = listing_limit
      update!(listing_limit: limit)
      AdminAction.record(actor: moderator, action: "change_listing_limit", target: self, reason:,
                         metadata: { from: previous, to: listing_limit })
    end
  end

  def change_role_by(admin, role:, reason:)
    transaction do
      previous = self.role
      update!(role:)
      sessions.delete_all if previous != self.role # New role, new sign-in with the right lifetime.
      AdminAction.record(actor: admin, action: "change_role", target: self, reason:, metadata: { from: previous, to: self.role })
    end
  end

  def staff?
    moderator? || admin?
  end

  def banned?
    banned_at.present?
  end

  def display_name
    name.presence || PhoneNumber.mask(phone)
  end
end
