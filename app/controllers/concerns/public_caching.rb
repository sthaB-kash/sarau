# frozen_string_literal: true

# Public pages (home, search, listing pages) are the same for every visitor, so
# Solid Cache and the CDN can serve them. Such a response must not set a cookie,
# carry a CSRF token or mention the visitor. Signed-in parts load separately
# from private endpoints, inside lazy Turbo Frames.
module PublicCaching
  extend ActiveSupport::Concern

  CDN_TTL = 60.seconds

  private
    # Marks the response as public: no session is loaded or written, so no
    # Set-Cookie header, and the layout leaves out the CSRF meta tags.
    def public_page(browser_ttl: 0)
      @public_page = true
      request.session_options[:skip] = true
      expires_in browser_ttl, public: true, stale_while_revalidate: 30, "s-maxage": CDN_TTL.to_i
    end

    # For per-visitor responses: never stored by the browser or the CDN.
    def private_page
      response.headers["Cache-Control"] = "private, no-store"
    end
end
