# frozen_string_literal: true

# The visitor-specific part of a listing page (save state, contact button,
# owner tools). Loaded into a lazy Turbo Frame so the listing page itself can
# be cached publicly.
class Listings::ActionsController < ApplicationController
  include ListingScoped

  def show
    private_page
    @favorite = current_user&.favorites&.exists?(listing: @listing)
  end
end
