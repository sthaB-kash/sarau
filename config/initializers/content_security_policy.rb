# Be sure to restart your server when you modify this file.

# Content Security Policy: only Sarau's own scripts and styles run. The two
# inline blocks (the import map and the unsupported-browser page's style)
# carry a per-response nonce. Images may also come from the photo CDN and the
# map tile server, and uploads go straight to the R2 originals bucket. The map
# on a listing page is a Google Maps embed, so Google may be framed, and only it.
#
# Set CSP_REPORT_ONLY=true to try a change without enforcing it.
#
# Nonces: private responses get a random one each time. Public pages (the ones
# PublicCaching marks, which skip the session) are shared through the CDN
# anyway, so they use one derived from the secret key that changes every hour.
# Their bodies then stay identical, so ETags match and browsers get 304s.
# Nothing on those pages echoes user input into a script context.

# Turns a URL or URL template into a CSP source: "https://photos.example.com".
# Tile templates like "https://{s}.tile.example.com/{z}/{x}/{y}.png" become
# "https://*.tile.example.com". Relative URLs (served by us) return nil.
csp_source = lambda do |url|
  next if url.blank? || url.start_with?("/")

  uri = URI.parse(url.sub("{s}.", "subdomain.").gsub(/\{[^}]+\}/, "0"))
  "#{uri.scheme}://#{uri.host.sub(/\Asubdomain\./, '*.')}" if uri.host
rescue URI::InvalidURIError
  nil
end

photos = csp_source.(ENV["PHOTOS_PUBLIC_URL"])
tiles = csp_source.(Rails.configuration.x.map_tile_url)
# Direct uploads PUT to R2 with a signed URL, path-style or bucket-subdomain style.
uploads = csp_source.(ENV["R2_ENDPOINT"])
uploads = [ uploads, uploads&.sub("://", "://*.") ].compact

Rails.application.configure do
  config.content_security_policy do |policy|
    policy.default_src :self
    policy.base_uri :self
    policy.object_src :none
    policy.frame_ancestors :none
    policy.frame_src "https://www.google.com"
    policy.form_action :self
    policy.font_src :self
    policy.manifest_src :self
    policy.worker_src :self
    policy.script_src :self
    policy.style_src :self
    # data: for blurred photo placeholders, blob: for previews in the photo picker.
    policy.img_src :self, :data, :blob, *[ photos, tiles ].compact
    policy.connect_src :self, *uploads
  end

  config.content_security_policy_nonce_generator = lambda do |request|
    if request.session_options[:skip]
      key = Rails.application.key_generator.generate_key("sarau csp nonce", 32)
      Base64.strict_encode64(OpenSSL::HMAC.digest("SHA256", key, (Time.now.to_i / 3600).to_s)).first(24)
    else
      SecureRandom.base64(16)
    end
  end
  config.content_security_policy_nonce_directives = %w[script-src style-src]
  config.content_security_policy_report_only = ENV["CSP_REPORT_ONLY"] == "true"
end
