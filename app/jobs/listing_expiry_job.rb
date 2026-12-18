# frozen_string_literal: true

# Hourly: listings past their 30 days leave search. The public_listings view
# already hides them by date; this keeps the status honest for owners and
# moderators.
class ListingExpiryJob < ApplicationJob
  queue_as :default

  def perform
    Listing.where(status: "active").where(expires_at: ...Time.current)
           .in_batches(of: 1000) { |batch| batch.update_all(status: "expired", updated_at: Time.current) }
  end
end
