# frozen_string_literal: true

module Admin
  class ReportsController < Admin::ApplicationController
    def scoped_resource
      super.includes(:listing, :reporter, :resolved_by)
    end

    def valid_action?(name, resource = resource_class)
      %w[index show].include?(name.to_s) && super
    end
  end
end
