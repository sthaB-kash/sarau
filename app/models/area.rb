# frozen_string_literal: true

# A neighbourhood renters can search by name, with a centre point used as the
# search origin when they do not share their location.
class Area < ApplicationRecord
  has_many :listings, dependent: :restrict_with_exception

  validates :slug, :name_en, :name_ne, :center, presence: true
  validates :slug, uniqueness: true

  scope :ordered, -> { order(:position, :name_en) }

  # Creates or updates the areas listed in config/areas.yml.
  def self.load_defaults
    YAML.load_file(Rails.root.join("config/areas.yml")).each_with_index do |attrs, index|
      area = find_or_initialize_by(slug: attrs.fetch("slug"))
      area.update!(name_en: attrs.fetch("name_en"), name_ne: attrs.fetch("name_ne"), position: index,
                   center: Geo.point(lat: attrs.fetch("lat"), lng: attrs.fetch("lng")))
    end
  end

  def name
    I18n.locale == :ne ? name_ne : name_en
  end

  def to_param
    slug
  end

  def lat = center.y
  def lng = center.x
end
