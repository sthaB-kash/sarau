# frozen_string_literal: true

# Listings in Administrate: read-only. Hiding and restoring go through the
# moderation actions, which require a reason and write the audit log.
module Admin
  class ListingsController < Admin::ApplicationController
    def scoped_resource
      super.includes(:user, :area, :photos)
    end

    def valid_action?(name, resource = resource_class)
      %w[index show].include?(name.to_s) && super
    end
  end
end
