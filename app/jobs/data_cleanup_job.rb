# frozen_string_literal: true

# Daily: deletes data Sarau no longer needs, so it is not kept "just in case".
#
# - expired sessions
# - sign-in codes after a day (only digests, but still not needed)
# - rate-limit counters after 30 days (the dashboard reads 14 days of SMS counts)
# - contact reveals after 90 days
class DataCleanupJob < ApplicationJob
  queue_as :default

  def perform
    Session.where(expires_at: ...Time.current).in_batches.delete_all
    PhoneVerification.where(created_at: ...1.day.ago).in_batches.delete_all
    UsageCounter.where(day: ...30.days.ago.to_date).in_batches.delete_all
    ContactReveal.where(created_at: ...90.days.ago).in_batches.delete_all
  end
end
