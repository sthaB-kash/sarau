require "test_helper"

# Pages the CDN may cache must be the same for everyone: no cookies, no CSRF
# token and nothing about the visitor. Signed-in parts load separately.
class PublicPagesTest < ActionDispatch::IntegrationTest
  PUBLIC_PATHS = -> do
    [ home_path(locale: "ne"), search_path(locale: "en", area: "baneshwor"), listing_path(listings(:baneshwor_room), locale: "ne"),
      listing_map_path(listings(:baneshwor_room), locale: "en"), safety_page_path(locale: "ne") ]
  end

  test "public pages set no cookie and carry no CSRF token, even for signed-in users" do
    sign_in_as(users(:renter))
    instance_exec(&PUBLIC_PATHS).each do |path|
      get path
      assert_response :success
      assert_nil response.headers["Set-Cookie"], path
      assert_no_match(/csrf-token|authenticity_token/, response.body, path)
      assert_match(/public/, response.headers["Cache-Control"], path)
      assert_match(/s-maxage=60/, response.headers["Cache-Control"], path)
    end
  end

  test "public pages never mention the visitor or show phone numbers" do
    sign_in_as(users(:renter))
    instance_exec(&PUBLIC_PATHS).each do |path|
      get path
      [ users(:renter).name, PhoneNumber.local(users(:renter).phone), PhoneNumber.local(users(:owner).phone) ].each do |secret|
        assert_no_match(/#{Regexp.escape(secret)}/, response.body, "#{path} leaks #{secret}")
      end
    end
  end

  test "the listing page never contains the exact location" do
    room = listings(:baneshwor_room)
    get listing_path(room, locale: "en")
    assert_no_match(/#{room.location.y}|#{room.location.x}/, response.body)
  end

  test "the personal part of a listing page is private" do
    get listing_actions_path(listings(:baneshwor_room), locale: "en")
    assert_equal "private, no-store", response.headers["Cache-Control"]
  end

  test "a Nepali page has no English copy and an English page no Nepali copy" do
    get listing_path(listings(:baneshwor_room), locale: "ne")
    %w[listings.show.share listings.show.show_map footer.safety_tip nav.search].each do |key|
      assert_match I18n.t(key, locale: :ne), response.body
      assert_no_match I18n.t(key, locale: :en), response.body
    end

    get listing_path(listings(:baneshwor_room), locale: "en")
    %w[listings.show.share listings.show.show_map footer.safety_tip nav.search].each do |key|
      assert_match I18n.t(key, locale: :en), response.body
      assert_no_match I18n.t(key, locale: :ne), response.body
    end
  end

  test "listing pages have link previews for Facebook, Viber and WhatsApp" do
    get listing_path(listings(:baneshwor_room), locale: "en")
    assert_select "meta[property='og:title'][content*='Sunny room']"
    assert_select "meta[property='og:image'][content$='og.jpg']"
    assert_select "link[rel=canonical][href$='/en/listings/#{listings(:baneshwor_room).id}']"
  end
end
