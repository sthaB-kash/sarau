require "test_helper"

class SecurityHeadersTest < ActionDispatch::IntegrationTest
  test "pages send a strict Content Security Policy" do
    get home_path(locale: "ne")
    csp = response.headers["Content-Security-Policy"]
    assert_match "default-src 'self'", csp
    assert_match "object-src 'none'", csp
    assert_match "frame-ancestors 'none'", csp
    assert_match(/script-src 'self' 'nonce-[^']+'/, csp)
    assert_match(/style-src 'self' 'nonce-[^']+'/, csp)
    assert_no_match(/unsafe-inline|unsafe-eval/, csp)
    assert_match "https://tile.openstreetmap.org", csp
    assert_match "frame-src https://www.google.com", csp
  end

  test "the import map carries the nonce from the header" do
    get home_path(locale: "ne")
    nonce = response.headers["Content-Security-Policy"][/'nonce-([^']+)'/, 1]
    assert_select "script[type=importmap][nonce=?]", nonce
    assert_select "meta[name=csp-nonce][content=?]", nonce
  end

  test "no page has inline scripts, styles or event handlers without a nonce" do
    [ home_path(locale: "ne"), search_path(locale: "en", area: "baneshwor"),
      listing_path(listings(:baneshwor_room), locale: "ne"), safety_page_path(locale: "en") ].each do |path|
      get path
      assert_select "script:not([nonce]):not([src])", 0, path
      assert_select "style:not([nonce])", 0, path
      assert_select "[style]", 0, path
      assert_no_match(/\son[a-z]+="/, response.body, path)
    end
  end

  test "the unsupported-browser page's style carries the nonce" do
    get home_path(locale: "ne"), headers: { "User-Agent" => "Mozilla/5.0 (Windows NT 6.1; Trident/7.0; rv:11.0) like Gecko" }
    assert_response :not_acceptable
    nonce = response.headers["Content-Security-Policy"][/'nonce-([^']+)'/, 1]
    assert_select "style[nonce=?]", nonce
  end

  test "public pages share an hourly nonce so they stay cacheable; private ones get a fresh one" do
    nonce = -> { response.headers["Content-Security-Policy"][/'nonce-([^']+)'/, 1] }
    get home_path(locale: "ne")
    first = nonce.call
    get home_path(locale: "ne")
    assert_equal first, nonce.call

    travel 1.hour do
      get home_path(locale: "ne")
      assert_not_equal first, nonce.call
    end

    sign_in_as(users(:renter))
    get account_path(locale: "en")
    private_nonce = nonce.call
    get account_path(locale: "en")
    assert_not_equal private_nonce, nonce.call
  end

  test "the policy never contains a raw tile template" do
    get home_path(locale: "ne")
    assert_no_match(/\{/, response.headers["Content-Security-Policy"])
  end

  test "only location, camera and fullscreen are allowed, and only for Sarau" do
    get home_path(locale: "ne")
    policy = response.headers["Permissions-Policy"]
    assert_match "geolocation=(self)", policy
    assert_match "camera=(self)", policy
    assert_match "microphone=()", policy
    assert_match "payment=()", policy
  end
end
