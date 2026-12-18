# frozen_string_literal: true

# A room, flat, house, shop or plot that an owner (or a broker) is renting out or
# selling. The exact pin is private; everything public uses public_location.
class Listing < ApplicationRecord
  KINDS = %w[room flat apartment house building shop land].freeze
  AMENITIES = %w[water bike_parking car_parking wifi attached_bathroom kitchen furnished balcony sunny pets].freeze
  LIFETIME = 30.days
  MAX_PHOTOS = 15

  belongs_to :user
  belongs_to :area
  has_many :photos, -> { order(:position, :id) }, dependent: :destroy, inverse_of: :listing
  has_many :favorites, dependent: :delete_all
  has_many :contact_reveals, dependent: :delete_all
  has_many :reports, dependent: :nullify

  enum :kind, KINDS.index_by(&:itself), validate: true
  enum :purpose, { rent: "rent", sale: "sale" }, default: "rent", validate: true
  enum :poster_type, { owner: "owner", broker: "broker" }, prefix: :posted_by, validate: true
  enum :status, { active: "active", taken: "taken", expired: "expired", hidden: "hidden" }, default: "active", validate: true

  normalizes :title, with: ->(title) { title.squish }
  normalizes :amenities, with: ->(amenities) { Array(amenities).compact_blank.uniq & AMENITIES }

  validates :title, presence: true, length: { in: 5..90 }
  validates :description, length: { maximum: 3000 }
  validates :price_npr, numericality: { only_integer: true, greater_than: 0, less_than: 100_000_000_000 }
  validates :bedrooms, numericality: { only_integer: true, in: 0..50 }, allow_nil: true
  validates :size_aana, numericality: { greater_than: 0, less_than: 100_000 }, allow_nil: true
  validates :location, :public_location, presence: true
  validate :pin_in_valley
  validate :photo_count
  validate :within_active_listing_limit, if: -> { active? && (new_record? || status_changed?) }

  before_validation :shift_public_location, if: :location_changed?
  before_validation :set_publication_dates, on: :create
  after_save :sync_photos, if: -> { @photo_ids }

  # The map pin, as the form sends it.
  def lat = location&.y
  def lng = location&.x

  def pin=(coordinates)
    lat, lng = coordinates.values_at(:lat, :lng).map { |value| Float(value, exception: false) }
    self.location = (Geo.point(lat:, lng:) if lat && lng)
  end

  # Attaches the owner's own photos in the order given. Photos belonging to
  # someone else, or already on another listing, are ignored. Applied after save,
  # so a form that fails validation changes nothing.
  def photo_ids=(ids)
    @photo_ids = Array(ids).compact_blank.map(&:to_i).uniq.first(MAX_PHOTOS + 1)
  end

  def cover_photo
    photos.find(&:ready?)
  end

  def visible_to_public?
    active? && expires_at.future?
  end

  def expired_by_date?
    expires_at.past?
  end

  # Another 30 days from today. Works on active and expired listings, and on
  # taken ones being put back up; hidden listings stay with the moderators.
  def renew
    return false if hidden?

    update(status: :active, expires_at: LIFETIME.from_now, expiry_reminded_at: nil)
  end

  # Moderation. Each takes the moderator and a reason, and is recorded in the
  # audit log in the same transaction.
  def hide_by(moderator, reason:)
    transaction do
      update!(status: :hidden)
      reports.open.update_all(status: "actioned", resolved_by_id: moderator.id, resolved_at: Time.current)
      AdminAction.record(actor: moderator, action: "hide_listing", target: self, reason:)
    end
  end

  def restore_by(moderator, reason:)
    transaction do
      update!(status: expired_by_date? ? :expired : :active)
      AdminAction.record(actor: moderator, action: "restore_listing", target: self, reason:)
    end
  end

  def dismiss_reports_by(moderator, reason:)
    transaction do
      count = reports.open.update_all(status: "dismissed", resolved_by_id: moderator.id, resolved_at: Time.current)
      AdminAction.record(actor: moderator, action: "dismiss_report", target: self, reason:, metadata: { reports: count })
    end
  end

  # The owner found someone: off the search at once, but kept for their records.
  def mark_taken
    update(status: :taken)
  end

  private
    def pin_in_valley
      return if location.nil? || Geo.in_valley?(lat:, lng:)

      errors.add(:location, :outside_valley)
    end

    def photo_count
      count = @photo_ids ? allowed_photo_ids.size : photos.size
      errors.add(:photos, :too_few) if count.zero?
      errors.add(:photos, :too_many, count: MAX_PHOTOS) if count > MAX_PHOTOS
    end

    def within_active_listing_limit
      others = user.listings.active.where.not(id:).count
      errors.add(:base, :listing_limit, count: user.listing_limit) if others >= user.listing_limit
    end

    def allowed_photo_ids
      return [] unless user

      allowed = user.photos.where(id: @photo_ids, listing_id: [ nil, id ].uniq).pluck(:id)
      @photo_ids & allowed
    end

    # Photos taken out of the form are deleted with their files.
    def sync_photos
      keep = allowed_photo_ids
      Photo.where(listing_id: id).where.not(id: keep).find_each(&:destroy!)
      keep.each_with_index { |photo_id, index| Photo.where(id: photo_id).update_all(listing_id: id, position: index) }
      @photo_ids = nil
      photos.reset
    end

    # The public point is chosen once, when the pin is set or moved, and stored.
    # Recalculating it per request would let anyone average the noise away.
    def shift_public_location
      self.public_location = location && Geo.shift(location)
    end

    def set_publication_dates
      self.published_at ||= Time.current
      self.expires_at ||= published_at + LIFETIME
    end
end
