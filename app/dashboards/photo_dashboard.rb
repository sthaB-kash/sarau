# frozen_string_literal: true

require "administrate/base_dashboard"

# Only used to show a listing's photos; there is no photos page in /admin.
class PhotoDashboard < Administrate::BaseDashboard
  ATTRIBUTE_TYPES = { id: Field::Number, status: Field::String, position: Field::Number }.freeze
  COLLECTION_ATTRIBUTES = %i[id status position].freeze
  SHOW_PAGE_ATTRIBUTES = COLLECTION_ATTRIBUTES
  FORM_ATTRIBUTES = [].freeze
end
