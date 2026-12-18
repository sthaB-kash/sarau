# frozen_string_literal: true

require "administrate/base_dashboard"

class ReportDashboard < Administrate::BaseDashboard
  ATTRIBUTE_TYPES = {
    id: Field::Number,
    listing: Field::BelongsTo,
    reporter: Field::BelongsTo.with_options(class_name: "User"),
    resolved_by: Field::BelongsTo.with_options(class_name: "User"),
    reason: Field::String,
    details: Field::Text,
    status: Field::String,
    listing_snapshot: Field::Text,
    resolved_at: Field::DateTime,
    created_at: Field::DateTime
  }.freeze

  COLLECTION_ATTRIBUTES = %i[id listing reason status reporter created_at].freeze
  SHOW_PAGE_ATTRIBUTES = %i[listing reason details status reporter resolved_by resolved_at listing_snapshot created_at].freeze
  FORM_ATTRIBUTES = [].freeze

  COLLECTION_FILTERS = {
    open: ->(resources) { resources.where(status: "open") }
  }.freeze

  def display_resource(report)
    "Report ##{report.id}"
  end
end
