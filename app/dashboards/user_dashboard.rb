# frozen_string_literal: true

require "administrate/base_dashboard"

# Users in /admin, for admins. Only the role can be changed here, and only with
# a reason, which goes to the audit log.
class UserDashboard < Administrate::BaseDashboard
  ATTRIBUTE_TYPES = {
    id: Field::Number,
    phone: Field::String,
    name: Field::String,
    role: Field::Select.with_options(collection: User.roles.keys),
    reason: Field::String,
    listing_limit: Field::Number,
    banned_at: Field::DateTime,
    listings: Field::HasMany,
    created_at: Field::DateTime
  }.freeze

  COLLECTION_ATTRIBUTES = %i[id phone name role listing_limit banned_at created_at].freeze
  SHOW_PAGE_ATTRIBUTES = %i[phone name role listing_limit banned_at listings created_at].freeze
  FORM_ATTRIBUTES = %i[role reason].freeze

  COLLECTION_FILTERS = {
    staff: ->(resources) { resources.where(role: %w[moderator admin]) },
    banned: ->(resources) { resources.where.not(banned_at: nil) }
  }.freeze

  def display_resource(user)
    "##{user.id} #{user.display_name}"
  end
end
