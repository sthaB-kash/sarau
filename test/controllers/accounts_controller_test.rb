require "test_helper"

class AccountsControllerTest < ActionDispatch::IntegrationTest
  test "asks visitors to sign in" do
    get account_path(locale: "en")
    assert_redirected_to new_verification_path(locale: "en")
  end

  test "users can change their name" do
    sign_in_as(users(:renter))
    patch account_path(locale: "en"), params: { user: { name: "  Sita   Sharma " } }
    assert_redirected_to account_path(locale: "en")
    assert_equal "Sita Sharma", users(:renter).reload.name
  end

  test "users cannot change anything else about themselves" do
    sign_in_as(users(:renter))
    patch account_path(locale: "en"), params: { user: { role: "admin", listing_limit: 500, phone: "9811111111" } }
    users(:renter).reload
    assert users(:renter).user?
    assert_equal 10, users(:renter).listing_limit
    assert_equal "+9779800000002", users(:renter).phone
  end

  test "deleting an account removes listings, photos and the phone number" do
    owner = users(:owner)
    listing_ids = owner.listing_ids
    photo_keys = owner.photos.pluck(:storage_key)
    report = Report.file(listing: listings(:baneshwor_flat), reporter: owner, reason: "scam")
    audit = AdminAction.record(actor: users(:admin), action: "ban_user", target: owner, reason: "test")
    sign_in_as(owner)

    assert_enqueued_jobs photo_keys.size, only: PhotoPurgeJob do
      delete account_path(locale: "en")
    end

    assert_redirected_to home_path(locale: "en")
    assert_not User.exists?(owner.id)
    assert_not User.exists?(phone: owner.phone)
    assert_empty Listing.where(id: listing_ids)
    assert_empty Photo.where(storage_key: photo_keys)
    assert_empty Session.where(user_id: owner.id)
    assert_nil report.reload.reporter_id, "reports stay as abuse records, without the reporter"
    assert AdminAction.exists?(audit.id), "the audit log is never touched"
    assert_nil cookies[:sarau_session].presence
  end

  test "a banned user who deletes their account cannot come back with the same number" do
    user = users(:renter)
    sign_in_as(user)
    user.update!(banned_at: Time.current)
    delete account_path(locale: "en")

    assert BannedPhone.banned?(user.phone)
    assert_not User.exists?(phone: user.phone)
  end
end
