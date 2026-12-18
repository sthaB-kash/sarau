# frozen_string_literal: true

# The audit log, read-only.
module Admin
  class AdminActionsController < Admin::ApplicationController
    def valid_action?(name, resource = resource_class)
      %w[index show].include?(name.to_s) && super
    end
  end
end
