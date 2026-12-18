# Reports whether the app can reach its database and use PostGIS, which every
# nearby search depends on. Rails' built-in /up only proves that the app booted.
class HealthController < ActionController::API
  def show
    ActiveRecord::Base.connection_pool.with_connection do |connection|
      connection.select_value("SELECT postgis_lib_version()")
    end

    render json: { status: "ok" }
  rescue ActiveRecord::ActiveRecordError => error
    Rails.logger.error("Health check failed: #{error.class}: #{error.message}")
    render json: { status: "unavailable" }, status: :service_unavailable
  end
end
