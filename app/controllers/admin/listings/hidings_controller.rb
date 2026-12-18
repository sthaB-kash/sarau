# frozen_string_literal: true

# Hide (create) or restore (destroy) a listing.
class Admin::Listings::HidingsController < Admin::BaseController
  def create
    listing = authorize Listing.find(params[:listing_id]), :moderate?, policy_class: Admin::ListingPolicy
    listing.hide_by(current_user, reason:)
    redirect_back_or_to admin_moderation_path, notice: "Hidden: #{listing.title}"
  end

  def destroy
    listing = authorize Listing.find(params[:listing_id]), :moderate?, policy_class: Admin::ListingPolicy
    listing.restore_by(current_user, reason:)
    redirect_back_or_to admin_moderation_path, notice: "Restored: #{listing.title}", status: :see_other
  end
end
