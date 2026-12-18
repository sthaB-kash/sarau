require "test_helper"

class BrowserSupportTest < ActionDispatch::IntegrationTest
  test "lets Chrome 111 in" do
    get home_path(locale: "ne"), headers: { "User-Agent" => "Mozilla/5.0 (Linux; Android 10) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/111.0.0.0 Mobile Safari/537.36" }
    assert_response :success
  end

  test "shows a friendly page in both languages to older browsers" do
    get home_path(locale: "ne"), headers: { "User-Agent" => "Mozilla/5.0 (Linux; Android 8.1) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/90.0.4430.91 Mobile Safari/537.36" }
    assert_response :not_acceptable
    assert_match "ब्राउजर", response.body
    assert_match "Your browser is too old", response.body
    assert_equal "no-store", response.headers["Cache-Control"]
  end
end
