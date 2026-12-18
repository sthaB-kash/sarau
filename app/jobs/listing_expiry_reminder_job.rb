# frozen_string_literal: true

# Hourly: texts owners whose listing expires within 3 days, once per listing
# per 30 days (renewing clears expiry_reminded_at). Off unless
# EXPIRY_REMINDERS=true, because every SMS costs money. Reminders share the
# global daily SMS budget with sign-in codes, and stop as soon as only 20% is
# left, so they can never use up what sign-ins need.
class ListingExpiryReminderJob < ApplicationJob
  queue_as :default

  NOTICE = 3.days
  BUDGET_RESERVED_FOR_SIGN_IN = 0.2

  def self.enabled?
    ActiveModel::Type::Boolean.new.cast(ENV.fetch("EXPIRY_REMINDERS", "false"))
  end

  def perform
    return unless self.class.enabled?

    due.find_each do |listing|
      break unless budget_left?

      listing.update_columns(expiry_reminded_at: Time.current)
      next unless PhoneVerification.consume_global_budget

      remind(listing)
    end
  end

  private
    def due
      Listing.where(status: "active", expiry_reminded_at: nil, expires_at: Time.current..NOTICE.from_now)
             .joins(:user).where(users: { banned_at: nil }).includes(:user)
    end

    def budget_left?
      used = UsageCounter.today("sms_global", "all")
      used < PhoneVerification.daily_budget * (1 - BUDGET_RESERVED_FOR_SIGN_IN)
    end

    def remind(listing)
      locale = listing.user.locale
      url = Rails.application.routes.url_helpers.account_listings_url(locale:, **default_url_options)
      body = I18n.t("sms.expiry_reminder", locale:, title: listing.title.truncate(40), url:)
      SmsJob.deliver_later(to: listing.user.phone, body:)
    end

    def default_url_options
      Rails.application.config.action_mailer.default_url_options || { host: "localhost", port: 3000 }
    end
end
