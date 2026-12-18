require "test_helper"

class Listings::ContactsControllerTest < ActionDispatch::IntegrationTest
  test "visitors who are not signed in never see the number" do
    get listing_actions_path(listings(:baneshwor_room), locale: "en")
    assert_no_match PhoneNumber.local(users(:owner).phone), response.body
    assert_select "a[href='/en/verification/new']", /Sign in to contact/

    post listing_contact_path(listings(:baneshwor_room), locale: "en")
    assert_redirected_to new_verification_path(locale: "en")
  end

  test "signed-in renters see the number, WhatsApp and the exact pin" do
    room = listings(:baneshwor_room)
    sign_in_as(users(:renter))
    post listing_contact_path(room, locale: "en")
    assert_response :success
    assert_match PhoneNumber.local(users(:owner).phone), response.body
    assert_select "a[href^='tel:+977']"
    assert_select "a[href^='https://wa.me/977']"
    assert_select "a[href*='mlat=#{room.location.y}']"
    assert_equal "private, no-store", response.headers["Cache-Control"]
  end

  test "limits reveals to 30 listings a day, without counting repeats" do
    sign_in_as(users(:renter))
    2.times { post listing_contact_path(listings(:baneshwor_room), locale: "en") }
    assert_equal 1, UsageCounter.today("contact_reveal", "user:#{users(:renter).id}")

    (ContactReveal::DAILY_LIMIT - 1).times { UsageCounter.consume("contact_reveal", "user:#{users(:renter).id}", limit: 100) }
    post listing_contact_path(listings(:thamel_room), locale: "en")
    assert_response :too_many_requests
    assert_no_match PhoneNumber.local(users(:owner).phone), response.body
  end

  test "hidden listings cannot be contacted" do
    sign_in_as(users(:renter))
    post listing_contact_path(listings(:hidden_room), locale: "en")
    assert_response :forbidden
  end
end
