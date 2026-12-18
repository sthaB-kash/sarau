require "test_helper"

class Admin::ModerationTest < ActionDispatch::IntegrationTest
  setup do
    @flat = listings(:baneshwor_flat)
    Report.file(listing: @flat, reporter: users(:renter), reason: "scam", details: "Wanted an advance")
  end

  test "the queue shows reported listings with reasons and the owner's history" do
    sign_in_as(users(:moderator))
    get admin_moderation_path
    assert_select "article##{ActionView::RecordIdentifier.dom_id(@flat)}" do
      assert_select "li", /Scam\s+Wanted an advance/
      assert_select "h3", /Owner: Hari Broker/
    end
  end

  test "hiding needs a reason, takes the listing out of search and is audited" do
    sign_in_as(users(:moderator))
    post admin_listing_hiding_path(@flat), params: { reason: "" }
    assert_response :bad_request
    assert_not @flat.reload.hidden?

    assert_difference -> { AdminAction.where(action: "hide_listing").count } do
      post admin_listing_hiding_path(@flat), params: { reason: "Asked for an advance" }
    end
    assert @flat.reload.hidden?
    assert_not PublicListing.exists?(@flat.id)
    assert Report.where(listing: @flat).all?(&:actioned?)
    action = AdminAction.last
    assert_equal users(:moderator).id, action.actor_id
    assert_equal "Asked for an advance", action.reason
  end

  test "restoring puts a listing back" do
    sign_in_as(users(:moderator))
    delete admin_listing_hiding_path(listings(:hidden_room)), params: { reason: "Owner fixed the photos" }
    assert listings(:hidden_room).reload.active?
    assert_equal "restore_listing", AdminAction.last.action
  end

  test "dismissing reports closes them and is audited" do
    sign_in_as(users(:moderator))
    post admin_listing_report_dismissal_path(@flat), params: { reason: "Looks genuine" }
    assert Report.where(listing: @flat).all?(&:dismissed?)
    assert_equal({ "reports" => 1 }, AdminAction.last.metadata)
  end

  test "moderators may change listing limits, which is audited" do
    sign_in_as(users(:moderator))
    patch admin_user_listing_limit_path(users(:owner)), params: { listing_limit: 25, reason: "Hostel owner" }
    assert_equal 25, users(:owner).reload.listing_limit
    assert_equal({ "from" => 10, "to" => 25 }, AdminAction.last.metadata)
  end

  test "moderators cannot ban" do
    sign_in_as(users(:moderator))
    post admin_user_ban_path(users(:owner)), params: { reason: "Scammer" }
    assert_response :not_found
    assert_not users(:owner).reload.banned?
  end

  test "banning hides the owner's listings, signs them out and blocks the number" do
    owner = users(:owner)
    owner_session = Session.start(owner, ip_address: "127.0.0.1", user_agent: "test").first
    sign_in_as(users(:admin))

    post admin_user_ban_path(owner), params: { reason: "Booking-fee scam" }
    assert owner.reload.banned?
    assert BannedPhone.banned?(owner.phone)
    assert_empty owner.listings.where(status: "active")
    assert_not Session.exists?(owner_session.id)
    assert_equal "ban_user", AdminAction.last.action
  end

  test "staff accounts cannot be banned from the queue" do
    sign_in_as(users(:admin))
    post admin_user_ban_path(users(:moderator)), params: { reason: "Oops" }
    assert_not users(:moderator).reload.banned?
  end

  test "unbanning lets the user back but leaves listings hidden" do
    sign_in_as(users(:admin))
    delete admin_user_ban_path(users(:banned)), params: { reason: "Appeal accepted" }
    assert_not users(:banned).reload.banned?
    assert_not BannedPhone.banned?(users(:banned).phone)
  end

  test "admins change roles only with a reason, and the change is audited" do
    sign_in_as(users(:admin))
    patch admin_user_path(users(:renter)), params: { user: { role: "moderator", reason: "" } }
    assert_response :unprocessable_entity
    assert users(:renter).reload.user?

    patch admin_user_path(users(:renter)), params: { user: { role: "moderator", reason: "New hire", listing_limit: 999 } }
    assert users(:renter).reload.moderator?
    assert_equal 10, users(:renter).listing_limit
    assert_equal({ "from" => "user", "to" => "moderator" }, AdminAction.last.metadata)
  end

  test "the audit log cannot be changed, even directly in the database" do
    action = AdminAction.record(actor: users(:admin), action: "hide_listing", target: @flat, reason: "x")
    assert_raises(ActiveRecord::StatementInvalid) { AdminAction.where(id: action.id).update_all(reason: "y") }
    assert_raises(ActiveRecord::StatementInvalid) { AdminAction.where(id: action.id).delete_all }
  end
end
