# frozen_string_literal: true

# Runs once on the first day the app-wide SMS budget runs out. It logs an error
# (picked up by whatever log alerting is in place) and emails ADMIN_ALERT_EMAILS
# if it is set. The admin dashboard also shows the day's SMS count.
class SmsBudgetAlertJob < ApplicationJob
  queue_as :sms

  def perform
    Rails.logger.error("SMS daily budget of #{PhoneVerification.daily_budget} reached; sign-in codes are paused until midnight")
    AdminMailer.sms_budget_reached.deliver_now if AdminMailer.recipients.any?
  end
end
