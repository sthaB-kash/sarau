require "test_helper"

class Listings::ReportsControllerTest < ActionDispatch::IntegrationTest
  test "a signed-in renter reports a listing, and the listing is snapshotted" do
    sign_in_as(users(:renter))
    get new_listing_report_path(listings(:baneshwor_flat), locale: "en")
    assert_response :success

    assert_difference -> { Report.open.count } do
      post listing_reports_path(listings(:baneshwor_flat), locale: "en"), params: { report: { reason: "broker_as_owner", details: "Asked for a fee" } }
    end
    assert_select "h1", "Thanks, we'll take a look"
    report = Report.last
    assert_equal users(:renter), report.reporter
    assert_equal "Two bedroom flat with parking", report.listing_snapshot["title"]
  end

  test "reporting twice updates the open report" do
    sign_in_as(users(:renter))
    post listing_reports_path(listings(:baneshwor_flat), locale: "en"), params: { report: { reason: "scam" } }
    assert_no_difference -> { Report.count } do
      post listing_reports_path(listings(:baneshwor_flat), locale: "en"), params: { report: { reason: "fake_photos" } }
    end
    assert Report.last.fake_photos?
  end

  test "rejects an unknown reason" do
    sign_in_as(users(:renter))
    post listing_reports_path(listings(:baneshwor_flat), locale: "en"), params: { report: { reason: "boring" } }
    assert_response :unprocessable_entity
  end
end
