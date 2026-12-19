# frozen_string_literal: true

# Cookie-based sign-in backed by the sessions table. The session is looked up
# only when something asks for it, so public pages that never call
# current_user stay identical for every visitor and safe for the CDN to cache.
module Authentication
  extend ActiveSupport::Concern

  COOKIE = :sarau_session
  # Holds no secret, only "1": cached pages are the same for everyone, so the
  # header reads this in the browser to show "Account" instead of "Sign in".
  HINT_COOKIE = :signed_in

  included do
    helper_method :current_user, :signed_in?
  end

  class_methods do
    def require_sign_in(**options)
      before_action :require_sign_in, **options
    end
  end

  private
    def current_user
      resume_session&.user
    end

    def signed_in?
      current_user.present?
    end

    def resume_session
      return Current.session if Current.session

      Current.session = Session.find_by_token(cookies[COOKIE])
    end

    def require_sign_in
      return if signed_in?

      session[:return_to] = request.fullpath if request.get? || request.head?
      redirect_to new_verification_path, alert: t("sessions.sign_in_required")
    end

    def start_session_for(user)
      reset_session
      record, token = Session.start(user, ip_address: request.remote_ip, user_agent: request.user_agent)
      cookies[COOKIE] = { value: token, expires: record.expires_at, httponly: true, same_site: :lax,
                          secure: Rails.env.production? }
      cookies[HINT_COOKIE] = { value: "1", expires: record.expires_at, same_site: :lax,
                               secure: Rails.env.production? }
      Current.session = record
    end

    def end_session
      resume_session&.destroy
      Current.session = nil
      cookies.delete(COOKIE)
      cookies.delete(HINT_COOKIE)
      reset_session
    end

    def after_sign_in_path
      session.delete(:return_to).presence || home_path
    end
end
