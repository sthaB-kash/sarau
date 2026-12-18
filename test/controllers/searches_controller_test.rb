require "test_helper"

class SearchesControllerTest < ActionDispatch::IntegrationTest
  test "lists nearby rentals with price, area and distance" do
    get search_path(locale: "en", lat: 27.6915, lng: 85.3420)
    assert_response :success
    assert_select "article", 4
    assert_select "article", text: /Rs 12,000 \/month/
    assert_select "article", text: /Room, Baneshwor/
    assert_select "article span", text: /\A\s*\d+ m\s*\z|km/
  end

  test "lazy-loads every photo after the first two, with srcset" do
    get search_path(locale: "en", lat: 27.6915, lng: 85.3420)
    assert_select "img[srcset][loading=eager]", 2
    assert_select "img[srcset][loading=lazy]", 2
  end

  test "offers a wider distance or fewer filters when nothing is found" do
    get search_path(locale: "en", lat: 27.6915, lng: 85.3420, radius_km: 3, kinds: [ "shop" ])
    assert_select "h2", "Nothing here yet"
    assert_select "a[href*='radius_km=5']", "Search within 5 km"
    assert_select "a", "Clear filters"
  end

  test "pages with a lazy frame instead of OFFSET" do
    base = listings(:baneshwor_room).attributes.except("id", "created_at", "updated_at")
    Listing.insert_all!(Array.new(20) { |i| base.merge("title" => "Copy #{i}", "published_at" => i.minutes.ago) })
    get search_path(locale: "en", lat: 27.6915, lng: 85.3420)
    assert_select "turbo-frame[loading=lazy][src*='cursor=']", 1
    assert_no_match(/offset|page=/i, css_select("turbo-frame[loading=lazy]").first["src"])
  end

  test "shows a map of results when asked" do
    get search_path(locale: "en", area: "baneshwor", view: "map")
    assert_select "[data-controller=map][data-map-markers-value]"
  end

  test "map markers use the public point, not the exact pin" do
    get search_path(locale: "en", area: "baneshwor", view: "map")
    markers = JSON.parse(css_select("[data-controller=map]").first["data-map-markers-value"])
    room = listings(:baneshwor_room)
    assert_includes markers.map { _1["lat"] }, room.public_location.y
    assert_not_includes markers.map { _1["lat"] }, room.location.y
  end
end
