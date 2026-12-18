# frozen_string_literal: true

# Posting a listing, and its public page.
class ListingsController < ApplicationController
  require_sign_in only: %i[new create edit update destroy]
  before_action :set_own_listing, only: %i[edit update destroy]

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
      redirect_to account_listings_path, notice: t(".created")
    else
      render :new, status: :unprocessable_entity
    end
  end

  def edit
  end

  def update
    if @listing.update(listing_params)
      redirect_to account_listings_path, notice: t(".updated")
    else
      render :edit, status: :unprocessable_entity
    end
  end

  def destroy
    @listing.destroy!
    redirect_to account_listings_path, notice: t(".deleted"), status: :see_other
  end

  private
    # Owners reach only their own listings; anyone else gets a 404, not a hint
    # that the listing exists.
    def set_own_listing
      private_page
      @listing = authorize current_user.listings.includes(:photos).find(params[:id])
    end

    def listing_params
      params.expect(listing: [ :kind, :purpose, :poster_type, :title, :description, :price_npr, :bedrooms,
                               :size_aana, :area_id, { pin: %i[lat lng] }, { amenities: [] }, { photo_ids: [] } ])
    end
end
