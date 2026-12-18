# frozen_string_literal: true

# The renter's saved listings.
class FavoritesController < ApplicationController
  require_sign_in

  def index
    private_page
    @listings = current_user.favorite_listings.includes(:area, :photos).order("favorites.created_at DESC").limit(100)
  end
end
