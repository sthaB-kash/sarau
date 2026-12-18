# frozen_string_literal: true

# Posting a listing, and its public page.
class ListingsController < ApplicationController
  require_sign_in only: %i[new create]

  def show
    @listing = Listing.includes(:area, :photos).find(params[:id])
    if @listing.visible_to_public?
      public_page
    else
      authorize @listing
      private_page
    end
  end

  def new
    @listing = authorize current_user.listings.build(purpose: params[:purpose].presence_in(%w[rent sale]) || "rent")
  end

  def create
    @listing = authorize current_user.listings.build
    @listing.assign_attributes(listing_params)

    if @listing.save
      redirect_to listing_path(@listing), notice: t(".created")
    else
      render :new, status: :unprocessable_entity
    end
  end

  private
    def listing_params
      params.expect(listing: [ :kind, :purpose, :poster_type, :title, :description, :price_npr, :bedrooms,
                               :size_aana, :area_id, { pin: %i[lat lng] }, { amenities: [] }, { photo_ids: [] } ])
    end
end
