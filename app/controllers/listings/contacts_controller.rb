# frozen_string_literal: true

# Reveals the owner's phone number and the exact pin to a signed-in renter.
# Limited to 30 different listings per user per day, counted in PostgreSQL.
class Listings::ContactsController < ApplicationController
  include ListingScoped

  require_sign_in

  def create
    private_page
    @reveal = ContactReveal.reveal(user: current_user, listing: @listing)
    render :limit_reached, status: :too_many_requests unless @reveal
  end
end
