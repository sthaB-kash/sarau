# frozen_string_literal: true

# The admin dashboard's daily numbers for the last two weeks, cached for 10
# minutes so a busy dashboard never adds load to a busy site.
class DashboardStats
  DAYS = 14
  CACHE_TTL = 10.minutes

  Day = Data.define(:date, :new_listings, :new_users, :contact_reveals, :sms_sent, :reports_filed)

  def days
    Rails.cache.fetch([ "admin/dashboard_stats/v1", Date.current ], expires_in: CACHE_TTL) { build_days }
  end

  def totals
    Rails.cache.fetch([ "admin/dashboard_totals/v1" ], expires_in: CACHE_TTL) do
      { active_listings: PublicListing.count, open_reports: Report.open.count, users: User.count }
    end
  end

  private
    def build_days
      range = (DAYS - 1).days.ago.beginning_of_day..Time.current.end_of_day
      new_listings = per_day(Listing.where(created_at: range))
      new_users = per_day(User.where(created_at: range))
      reveals = per_day(ContactReveal.where(created_at: range))
      reports = per_day(Report.where(created_at: range))
      sms = UsageCounter.where(scope: "sms_global", day: range.begin.to_date..).group(:day).sum(:count)

      range.begin.to_date.upto(Date.current).map do |date|
        Day.new(date:, new_listings: new_listings[date].to_i, new_users: new_users[date].to_i,
                contact_reveals: reveals[date].to_i, sms_sent: sms[date].to_i, reports_filed: reports[date].to_i)
      end.reverse
    end

    # Counts by day in Nepal time.
    def per_day(scope)
      scope.group(Arel.sql("DATE(created_at AT TIME ZONE 'UTC' AT TIME ZONE 'Asia/Kathmandu')")).count
    end
end
