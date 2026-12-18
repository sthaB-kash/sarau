# frozen_string_literal: true

require "administrate/base_dashboard"

# Only used to show a listing's area; there is no areas page in /admin.
class AreaDashboard < Administrate::BaseDashboard
  ATTRIBUTE_TYPES = { id: Field::Number, name_en: Field::String }.freeze
  COLLECTION_ATTRIBUTES = %i[id name_en].freeze
  SHOW_PAGE_ATTRIBUTES = COLLECTION_ATTRIBUTES
  FORM_ATTRIBUTES = [].freeze

  def display_resource(area)
    area.name_en
  end
end
