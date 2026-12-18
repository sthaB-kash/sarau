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

  before_validation :shift_public_location, if: :location_changed?
  before_validation :set_publication_dates, on: :create

  private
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
