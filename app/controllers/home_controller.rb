# frozen_string_literal: true

# The landing page: where renters start a search. The same for everyone, so it
# is publicly cacheable; the figures on it come from the public listings only.
class HomeController < ApplicationController
  LATEST_LIMIT = 6
  STATS_TTL = 5.minutes

  # Everything here is the same for every visitor, so the page can be cached by the CDN.
  def show
    public_page
    @areas = Area.ordered
    @latest = ListingSearch.new(purpose: "rent", limit: LATEST_LIMIT).results.listings
    @area_counts = cached_counts("area") { PublicListing.group(:area_id).count }
    @kind_counts = cached_counts("kind") { PublicListing.group(:kind).count }
    @live_count = @area_counts.values.sum
  end

  private
    # Counting every live listing on each request is wasteful; a few minutes' staleness is fine.
    def cached_counts(name, &)
      Rails.cache.fetch("home/#{name}_counts/v1", expires_in: STATS_TTL, &)
    end
end
