require "test_helper"

class OwnerListingsTest < ActionDispatch::IntegrationTest
  test "my listings shows every listing with its state" do
    sign_in_as(users(:owner))
    get account_listings_path(locale: "en")
    assert_response :success
    assert_select "li", text: /Sunny room near Baneshwor Chowk/
    assert_select "li", text: /Hidden by a moderator/
    assert_select "li", text: /days left/
  end

  test "an owner edits their listing, and moving the pin moves the public point" do
    room = listings(:baneshwor_room)
    sign_in_as(users(:owner))
    get edit_listing_path(room, locale: "en")
    assert_response :success

    old_public = room.public_location
    patch listing_path(room, locale: "en"), params: { listing: { title: "Sunny room, now with Wi-Fi", pin: { lat: "27.7000", lng: "85.3300" } } }
    assert_redirected_to account_listings_path(locale: "en")
    room.reload
    assert_equal "Sunny room, now with Wi-Fi", room.title
    assert_not_equal old_public, room.public_location
  end

  test "nobody else can edit, renew, close or delete a listing" do
    room = listings(:baneshwor_room)
    sign_in_as(users(:renter))
    get edit_listing_path(room, locale: "en")
    assert_response :not_found
    patch listing_path(room, locale: "en"), params: { listing: { title: "Hacked title here" } }
    assert_response :not_found
    post listing_renewal_path(room, locale: "en")
    assert_response :not_found
    post listing_closure_path(room, locale: "en")
    assert_response :not_found
    delete listing_path(room, locale: "en")
    assert_response :not_found
    assert_equal "Sunny room near Baneshwor Chowk", room.reload.title
  end

  test "marking as taken removes it from search, and renewing puts it back for 30 days" do
    room = listings(:baneshwor_room)
    sign_in_as(users(:owner))

    post listing_closure_path(room, locale: "en")
    assert room.reload.taken?
    assert_not_includes ListingSearch.new(area: "baneshwor").results.listings.map(&:id), room.id

    Rails.cache.clear
    post listing_renewal_path(room, locale: "en")
    assert room.reload.active?
    assert_in_delta 30.days.from_now, room.expires_at, 5.seconds
    assert_includes ListingSearch.new(area: "baneshwor").results.listings.map(&:id), room.id
  end

  test "renewing an expired listing brings it back" do
    sign_in_as(users(:owner))
    post listing_renewal_path(listings(:expired_room), locale: "en")
    assert listings(:expired_room).reload.visible_to_public?
  end

  test "hidden listings stay hidden: the owner cannot renew or edit them" do
    sign_in_as(users(:owner))
    post listing_renewal_path(listings(:hidden_room), locale: "en")
    assert_response :forbidden
    assert listings(:hidden_room).reload.hidden?
  end

  test "deleting a listing deletes its photo files" do
    room = listings(:baneshwor_room)
    sign_in_as(users(:owner))
    assert_enqueued_jobs room.photos.count, only: PhotoPurgeJob do
      delete listing_path(room, locale: "en")
    end
    assert_not Listing.exists?(room.id)
  end
end
