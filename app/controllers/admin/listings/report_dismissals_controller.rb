# frozen_string_literal: true

# Dismiss all open reports on a listing that turned out to be fine.
class Admin::Listings::ReportDismissalsController < Admin::BaseController
  def create
    listing = authorize Listing.find(params[:listing_id]), :moderate?, policy_class: Admin::ListingPolicy
    listing.dismiss_reports_by(current_user, reason:)
    redirect_back_or_to admin_moderation_path, notice: "Reports dismissed: #{listing.title}"
  end
end
