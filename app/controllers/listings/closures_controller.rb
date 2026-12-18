# frozen_string_literal: true

# Marking a listing as taken (rented or sold), which takes it out of search.
class Listings::ClosuresController < ApplicationController
  require_sign_in

  def create
    listing = authorize current_user.listings.find(params[:listing_id]), :update?
    listing.mark_taken
    redirect_to account_listings_path, notice: t(".closed")
  end
end
