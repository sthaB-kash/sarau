# frozen_string_literal: true

# A row of the public_listings view: an active, unexpired listing with public
# fields only. Read-only. Only ListingSearch queries it.
class PublicListing < ApplicationRecord
  self.table_name = "public_listings"
  self.primary_key = "id"

  belongs_to :area

  def readonly? = true

  def cover_url(width = 400)
    PhotoStorage.url("#{cover_storage_key}/#{width}.webp") if cover_storage_key
  end

  def cover_srcset
    Photo::WIDTHS.map { |width| "#{cover_url(width)} #{width}w" }.join(", ") if cover_storage_key
  end

  def area_name
    I18n.locale == :ne ? area_name_ne : area_name_en
  end

  # Only present when the search had an origin (near me or an area).
  def distance_m
    self[:distance_m]&.round
  end

  def lat = public_location.y
  def lng = public_location.x
end
