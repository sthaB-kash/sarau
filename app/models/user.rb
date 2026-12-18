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
