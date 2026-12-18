# frozen_string_literal: true

require "administrate/base_dashboard"

# The audit log. Read-only, here and in the database.
class AdminActionDashboard < Administrate::BaseDashboard
  ATTRIBUTE_TYPES = {
    id: Field::Number,
    actor_label: Field::String,
    action: Field::String,
    target_type: Field::String,
    target_id: Field::Number,
    reason: Field::Text,
    metadata: Field::Text,
    created_at: Field::DateTime
  }.freeze

  COLLECTION_ATTRIBUTES = %i[created_at actor_label action target_type target_id reason].freeze
  SHOW_PAGE_ATTRIBUTES = %i[created_at actor_label action target_type target_id reason metadata].freeze
  FORM_ATTRIBUTES = [].freeze

  def display_resource(action)
    "#{action.action} ##{action.id}"
  end
end
