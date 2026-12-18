require "test_helper"

class LocaleTest < ActionDispatch::IntegrationTest
  test "/ redirects to Nepali by default, without caching the redirect" do
    get "/"
    assert_redirected_to "/ne"
    assert_match(/no-store/, response.headers["Cache-Control"])
  end

  test "/ redirects to English for browsers that prefer it" do
    get "/", headers: { "Accept-Language" => "en-US,en;q=0.9" }
    assert_redirected_to "/en"
  end

  test "/ follows a language the visitor picked before" do
    cookies[:locale] = "en"
    get "/", headers: { "Accept-Language" => "ne" }
    assert_redirected_to "/en"
  end

  test "Nepali pages are entirely in Nepali" do
    get home_path(locale: "ne")
    assert_select "html[lang=ne]"
    assert_select "h1", text: I18n.t("home.headline", locale: :ne)
    assert_no_match I18n.t("home.headline", locale: :en), response.body
  end

  test "English pages are entirely in English" do
    get home_path(locale: "en")
    assert_select "html[lang=en]"
    assert_select "h1", text: I18n.t("home.headline", locale: :en)
    assert_no_match I18n.t("home.headline", locale: :ne), response.body
  end

  test "links stay in the page's language and the switch points to the other one" do
    get home_path(locale: "en")
    assert_select "a[href='/en/verification/new']"
    assert_select "a[hreflang=ne][href='/ne']"
  end

  test "unknown languages are not routed" do
    get "/fr"
    assert_response :not_found
  end
end
