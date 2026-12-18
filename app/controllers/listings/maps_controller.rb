# frozen_string_literal: true

# The public map on a listing page, fetched only when the renter opens it, so
# the map code and tiles are never downloaded otherwise. Shows the shifted
# public point, never the exact pin.
class Listings::MapsController < ApplicationController
  include ListingScoped

  def show
    public_page
  end
end
