require "test_helper"

class PwaTest < ActionDispatch::IntegrationTest
  test "the manifest makes Sarau installable" do
    get "/manifest.json"
    assert_response :success
    manifest = JSON.parse(response.body)
    assert_equal "/", manifest["start_url"]
    assert_equal "standalone", manifest["display"]
    assert_includes manifest["icons"].map { _1["sizes"] }, "512x512"
    assert manifest["icons"].any? { _1["purpose"] == "maskable" }
    manifest["icons"].each { |icon| assert File.exist?(Rails.public_path.join(icon["src"].delete_prefix("/"))), icon["src"] }
  end

  test "pages link the manifest" do
    get home_path(locale: "ne")
    assert_select "link[rel=manifest][href='/manifest.json']"
  end

  test "the service worker is served as JavaScript and never caches private pages" do
    get "/service-worker.js"
    assert_response :success
    assert_equal "text/javascript", response.media_type
    assert_match "isPublic(response)", response.body
    assert_match "Turbo-Frame", response.body
    assert_match "/offline.html", response.body
  end

  test "the offline page exists in both languages" do
    page = Rails.public_path.join("offline.html").read
    assert_match "इन्टरनेट जडान छैन", page
    assert_match "You're offline", page
  end
end
