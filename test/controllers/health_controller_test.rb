require "test_helper"

class HealthControllerTest < ActionDispatch::IntegrationTest
  test "the built-in check succeeds when the app has booted" do
    get "/up"

    assert_response :success
  end

  test "reports ok when the database and PostGIS work" do
    get "/health"

    assert_response :success
    assert_equal({ "status" => "ok" }, response.parsed_body)
  end

  test "reports unavailable without leaking details when PostGIS is broken" do
    # The test's transaction is rolled back, which restores the function.
    ActiveRecord::Base.connection_pool.with_connection do |connection|
      connection.execute("ALTER FUNCTION postgis_lib_version() RENAME TO postgis_lib_version_missing")
    end

    get "/health"

    assert_response :service_unavailable
    assert_equal({ "status" => "unavailable" }, response.parsed_body)
  end
end
