# frozen_string_literal: true

# Renewing a listing for another 30 days, or putting a taken one back up.
class Listings::RenewalsController < ApplicationController
  require_sign_in

  def create
    listing = authorize current_user.listings.find(params[:listing_id]), :update?
    if listing.renew
      redirect_to account_listings_path, notice: t(".renewed")
    else
      redirect_to account_listings_path, alert: listing.errors.full_messages.to_sentence.presence || t(".failed")
    end
  end
end
