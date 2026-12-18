# frozen_string_literal: true

# Saving a listing to look at later.
class Listings::FavoritesController < ApplicationController
  include ListingScoped

  require_sign_in

  def create
    current_user.favorites.find_or_create_by!(listing: @listing)
    render_actions
  end

  def destroy
    current_user.favorites.where(listing: @listing).delete_all
    render_actions
  end

  private
    def render_actions
      private_page
      @favorite = current_user.favorites.exists?(listing: @listing)
      render "listings/actions/show"
    end
end
