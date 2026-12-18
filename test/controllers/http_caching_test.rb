require "test_helper"

# How public pages behave behind a CDN and in the browser cache.
class HttpCachingTest < ActionDispatch::IntegrationTest
  test "public pages answer 304 Not Modified to a matching ETag" do
    path = listing_path(listings(:baneshwor_room), locale: "en")
    get path
    etag = response.headers["ETag"]
    assert etag.present?

    get path, headers: { "If-None-Match" => etag }
    assert_response :not_modified
  end

  test "Vary keeps HTML and Turbo Frame responses apart in shared caches" do
    get search_path(locale: "en", area: "baneshwor")
    assert_match(/Accept/, response.headers["Vary"].to_s)
  end

  test "the language redirect is never cached, so each visitor gets their own" do
    get "/"
    assert_response :redirect
    assert_match(/no-store|no-cache|private/, response.headers["Cache-Control"])
  end

  test "the JSON search API is publicly cacheable for a short time" do
    get api_v1_search_path(area: "baneshwor")
    assert_response :success
    assert_match(/public/, response.headers["Cache-Control"])
    assert_nil response.headers["Set-Cookie"]
  end
end
