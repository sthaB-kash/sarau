# frozen_string_literal: true

# Base for Sarau's own admin pages (dashboard, moderation, moderation actions).
class Admin::BaseController < ActionController::Base
  include StaffOnly
  include Pundit::Authorization

  layout "admin"

  rescue_from Pundit::NotAuthorizedError, with: -> { head :not_found }

  private
    def pundit_user
      current_user
    end

    # Every moderation action needs a reason for the audit log.
    def reason
      params.require(:reason).to_s.strip.presence || raise(ActionController::ParameterMissing, :reason)
    end
end
