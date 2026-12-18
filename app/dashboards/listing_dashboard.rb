# frozen_string_literal: true

require "administrate/base_dashboard"

# Listings in /admin, read-only. The exact pin is left out on purpose.
class ListingDashboard < Administrate::BaseDashboard
  ATTRIBUTE_TYPES = {
    id: Field::Number,
    title: Field::String,
    user: Field::BelongsTo,
    area: Field::BelongsTo,
    kind: Field::String,
    purpose: Field::String,
    poster_type: Field::String,
    status: Field::String,
    price_npr: Field::Number.with_options(prefix: "Rs ", multiplier: 1),
    bedrooms: Field::Number,
    description: Field::Text,
    photos: Field::HasMany,
    reports: Field::HasMany,
    published_at: Field::DateTime,
    expires_at: Field::DateTime,
    created_at: Field::DateTime
  }.freeze

  COLLECTION_ATTRIBUTES = %i[id title status kind area price_npr user expires_at].freeze
  SHOW_PAGE_ATTRIBUTES = %i[title status user area kind purpose poster_type price_npr bedrooms description
                            photos reports published_at expires_at created_at].freeze
  FORM_ATTRIBUTES = [].freeze

  COLLECTION_FILTERS = {
    active: ->(resources) { resources.where(status: "active") },
    hidden: ->(resources) { resources.where(status: "hidden") },
    broker: ->(resources) { resources.where(poster_type: "broker") }
  }.freeze

  def display_resource(listing)
    "##{listing.id} #{listing.title}"
  end
end
