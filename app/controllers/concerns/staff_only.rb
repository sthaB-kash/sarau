# frozen_string_literal: true

# Access rules for everything under /admin:
#
# - only moderators and admins; everyone else gets a 404, so /admin reveals nothing
# - the session must come from an SMS code entered in the last 12 hours, so a
#   long-lived phone session from before a promotion is not enough
# - English only, and never cached
module StaffOnly
  extend ActiveSupport::Concern

  FRESH_SIGN_IN = 12.hours

  included do
    include Authentication

    before_action :require_staff
    around_action :use_english
    after_action -> { response.headers["Cache-Control"] = "private, no-store" }
  end

  private
    def require_staff
      session_record = resume_session
      if session_record.nil?
        session[:return_to] = request.fullpath if request.get? || request.head?
        redirect_to new_verification_path(locale: "en")
      elsif !current_user.staff? || current_user.banned?
        head :not_found
      elsif session_record.created_at < FRESH_SIGN_IN.ago
        end_session
        session[:return_to] = request.fullpath if request.get? || request.head?
        redirect_to new_verification_path(locale: "en"), alert: "Sign in again with a new SMS code to use the admin area."
      end
    end

    def require_admin
      head :not_found unless current_user&.admin?
    end

    def use_english(&)
      I18n.with_locale(:en, &)
    end
end
