require "test_helper"

class Listings::MapsControllerTest < ActionDispatch::IntegrationTest
  test "shows a Google Maps embed of the shifted public point, never the exact pin" do
    room = listings(:baneshwor_room)
    get listing_map_path(room, locale: "en")
    assert_response :success

    src = css_select("turbo-frame#listing_map iframe").first["src"]
    assert_match %r{\Ahttps://www\.google\.com/maps/embed}, src
    assert_includes CGI.unescape(src), "#{room.public_location.y},#{room.public_location.x}"
    assert_not_includes CGI.unescape(src), "#{room.location.y},#{room.location.x}"
  end

  test "the map has an accessible title and no inline style, which the CSP would block" do
    get listing_map_path(listings(:baneshwor_room), locale: "ne")
    assert_select "iframe[title=?]", I18n.t("listings.show.map_title", locale: :ne)
    assert_select "iframe[style]", count: 0
  end

  test "uses the Maps Embed API in the page's language when a key is set" do
    RailsGoogleMap.configuration.api_key = "test-key"
    get listing_map_path(listings(:baneshwor_room), locale: "ne")
    src = css_select("iframe").first["src"]
    assert_match %r{\Ahttps://www\.google\.com/maps/embed/v1/place\?key=test-key&}, src
    assert_includes src, "language=ne"
  ensure
    RailsGoogleMap.configuration.api_key = nil
  end
end
