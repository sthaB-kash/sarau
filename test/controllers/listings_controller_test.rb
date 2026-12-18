require "test_helper"

class ListingsControllerTest < ActionDispatch::IntegrationTest
  def listing_params(photo_ids:)
    { listing: { kind: "room", purpose: "rent", poster_type: "owner", title: "Bright room in Baneshwor",
                 price_npr: "11000", area_id: areas(:baneshwor).id, pin: { lat: "27.6915", lng: "85.3420" },
                 amenities: [ "water", "" ], photo_ids: } }
  end

  test "asks visitors to sign in before posting" do
    get new_listing_path(locale: "en")
    assert_redirected_to new_verification_path(locale: "en")
  end

  test "posts a listing with photos" do
    sign_in_as(users(:renter))
    photos = Array.new(2) { users(:renter).photos.create!(status: :ready) }
    get new_listing_path(locale: "en")
    assert_response :success

    assert_difference -> { users(:renter).listings.count } do
      post listings_path(locale: "en"), params: listing_params(photo_ids: photos.map(&:id))
    end
    listing = Listing.last
    assert_redirected_to listing_path(listing, locale: "en")
    assert_equal photos.map(&:id), listing.photos.map(&:id)
    assert_equal [ "water" ], listing.amenities
  end

  test "shows what to fix when the form is incomplete" do
    sign_in_as(users(:renter))
    post listings_path(locale: "en"), params: listing_params(photo_ids: [])
    assert_response :unprocessable_entity
    assert_select "[role=alert]", /photo/
  end

  test "banned users cannot post" do
    sign_in_as(users(:renter))
    users(:renter).update!(banned_at: Time.current)
    get new_listing_path(locale: "en")
    assert_response :forbidden
  end

  test "hidden listings are not public, but their owner can see them" do
    get listing_path(listings(:hidden_room), locale: "en")
    assert_response :forbidden

    sign_in_as(users(:owner))
    get listing_path(listings(:hidden_room), locale: "en")
    assert_response :success
  end
end
