# frozen_string_literal: true

# Users in Administrate, for admins. Role changes go through change_role_by, so
# they are recorded with a reason; nothing else about a user can be edited here.
module Admin
  class UsersController < Admin::ApplicationController
    def scoped_resource
      super.includes(:listings)
    end

    def update
      authorize_resource(requested_resource)
      reason = params.dig(:user, :reason).to_s.strip
      if reason.empty?
        flash.now[:error] = "Give a reason for the audit log."
        return render :edit, locals: { page: Administrate::Page::Form.new(dashboard, requested_resource) }, status: :unprocessable_entity
      end

      requested_resource.change_role_by(current_user, role: params.dig(:user, :role), reason:)
      redirect_to admin_user_path(requested_resource), notice: "Role updated."
    end

    def valid_action?(name, resource = resource_class)
      %w[index show edit update].include?(name.to_s) && super
    end
  end
end
