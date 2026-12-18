# frozen_string_literal: true

class ApplicationController < ActionController::Base
  include Localized
  include Authentication
  include PublicCaching
  include Pundit::Authorization

  # Rails' :modern list blocks many older Android phones. These are the oldest
  # browsers Tailwind 4 supports. Older ones get a short page in both languages.
  SUPPORTED_BROWSERS = { chrome: 111, safari: 16.4, firefox: 128, opera: 97, edge: 111, ie: false }.freeze
  allow_browser versions: SUPPORTED_BROWSERS, block: :render_unsupported_browser

  # Changes to the importmap will invalidate the etag for HTML responses
  stale_when_importmap_changes

  rescue_from Pundit::NotAuthorizedError, with: :render_forbidden

  private
    def pundit_user
      current_user
    end

    def render_unsupported_browser
      response.headers["Cache-Control"] = "no-store"
      render "errors/unsupported_browser", layout: false, status: :not_acceptable
    end

    def render_forbidden
      response.headers["Cache-Control"] = "no-store"
      respond_to do |format|
        format.html { render "errors/forbidden", status: :forbidden }
        format.any { head :forbidden }
      end
    end
end
