require "test_helper"

class DashboardStatsTest < ActiveSupport::TestCase
  test "counts each of the last 14 days in Nepal time, newest first" do
    travel_to Time.zone.parse("2026-12-18 12:00") do
      Report.file(listing: listings(:baneshwor_flat), reporter: users(:renter), reason: "scam")
      UsageCounter.consume("sms_global", "all", limit: 100)

      days = DashboardStats.new.days
      assert_equal 14, days.size
      assert_equal Date.new(2026, 12, 18), days.first.date
      assert_equal 1, days.first.reports_filed
      assert_equal 1, days.first.sms_sent
    end
  end

  test "is cached for 10 minutes" do
    before = DashboardStats.new.days.first.reports_filed
    Report.file(listing: listings(:baneshwor_flat), reporter: users(:renter), reason: "scam")
    assert_equal before, DashboardStats.new.days.first.reports_filed
    travel 11.minutes do
      assert_equal before + 1, DashboardStats.new.days.first.reports_filed
    end
  end
end
