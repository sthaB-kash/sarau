require "test_helper"

class Listings::FavoritesControllerTest < ActionDispatch::IntegrationTest
  test "saves and unsaves a listing, and lists saved ones" do
    sign_in_as(users(:renter))
    assert_difference -> { users(:renter).favorites.count } do
      post listing_favorite_path(listings(:thamel_room), locale: "en")
    end
    get favorites_path(locale: "en")
    assert_select "article", text: /Quiet room behind Thamel/

    delete listing_favorite_path(listings(:thamel_room), locale: "en")
    assert_equal 0, users(:renter).favorites.count
  end

  test "saved list needs sign-in" do
    get favorites_path(locale: "en")
    assert_redirected_to new_verification_path(locale: "en")
  end
end
