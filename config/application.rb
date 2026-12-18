require_relative "boot"

require "rails/all"

# Require the gems listed in Gemfile, including any gems
# you've limited to :test, :development, or :production.
Bundler.require(*Rails.groups)

module Sarau
  class Application < Rails::Application
    # Initialize configuration defaults for originally generated Rails version.
    config.load_defaults 8.1

    # Please, add to the `ignore` list any other `lib` subdirectories that do
    # not contain `.rb` files, or that should not be reloaded or eager loaded.
    # Common ones are `templates`, `generators`, or `middleware`, for example.
    config.autoload_lib(ignore: %w[assets tasks])

    config.time_zone = "Asia/Kathmandu"

    # PostGIS columns, the public_listings view and the audit-log trigger cannot be
    # described in schema.rb, so the schema is kept as SQL.
    config.active_record.schema_format = :sql

    # Nepali first; every public URL carries its language (/ne/..., /en/...).
    config.i18n.available_locales = %i[ne en]
    config.i18n.default_locale = :ne
    config.i18n.fallbacks = [ :en ]
    config.i18n.load_path += Dir[Rails.root.join("config/locales/**/*.yml")]

    # Active Storage's built-in routes include a direct-upload endpoint that anyone
    # can call. We draw only the routes we need in config/routes.rb and serve
    # photos straight from the CDN.
    config.active_storage.draw_routes = false
    # Signed upload URLs only need to live long enough to start an upload.
    config.active_storage.service_urls_expire_in = 10.minutes
    # Photos are resized by our own job, never on request.
    config.active_storage.variant_processor = :vips
    # PhotoProcessingJob reads every file once; Active Storage's own analysis
    # would download each original a second time.
    config.active_storage.analyzers = []
    config.active_storage.queues.purge = :default

    config.active_job.queue_adapter = :solid_queue

    # Browser features Sarau may use: location for "near me", the camera for
    # photos. Everything else that could track or charge people is off. Set as a
    # plain header because Rails' permissions_policy still sends the old
    # Feature-Policy syntax, which current browsers ignore.
    config.action_dispatch.default_headers["Permissions-Policy"] =
      "geolocation=(self), camera=(self), fullscreen=(self), microphone=(), usb=(), payment=(), " \
      "gyroscope=(), accelerometer=(), magnetometer=(), interest-cohort=()"

    # Map tiles. The public OpenStreetMap server is for development only: its usage
    # policy does not allow an app's traffic. Set MAP_TILE_URL to a provider in production.
    config.x.map_tile_url = ENV.fetch("MAP_TILE_URL", "https://tile.openstreetmap.org/{z}/{x}/{y}.png")
    config.x.map_tile_attribution = ENV.fetch("MAP_TILE_ATTRIBUTION",
      '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>')

    # Failed jobs at /admin/jobs, behind the admin sign-in instead of HTTP basic auth.
    config.mission_control.jobs.base_controller_class = "Admin::JobsBaseController"
    config.mission_control.jobs.http_basic_auth_enabled = false
  end
end
