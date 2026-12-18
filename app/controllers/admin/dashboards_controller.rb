# frozen_string_literal: true

# Daily numbers for admins, cached for 10 minutes.
class Admin::DashboardsController < Admin::BaseController
  before_action :require_admin

  def show
    @stats = DashboardStats.new.days
    @sms_today = UsageCounter.today("sms_global", "all")
    @sms_budget = PhoneVerification.daily_budget
  end
end
