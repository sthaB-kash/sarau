# frozen_string_literal: true

# For controllers nested under a listing that only work on live listings.
module ListingScoped
  extend ActiveSupport::Concern

  included do
    before_action :set_listing
  end

  private
    def set_listing
      @listing = Listing.find(params[:listing_id])
      authorize @listing, :show?
    end
end
