# frozen_string_literal: true

# The search results page, as a list or a map. The same for everyone, so it is
# publicly cacheable; all querying happens in ListingSearch.
class SearchesController < ApplicationController
  MAP_LIMIT = 50

  def show
    public_page
    @view = params[:view] == "map" ? "map" : "list"
    @search = ListingSearch.new(search_params.merge(limit: (MAP_LIMIT if @view == "map")).compact)
    @result = @search.valid? ? @search.results : ListingSearch::Result.new(listings: [], next_cursor: nil)
    @areas = Area.ordered

    # Pages after the first are fetched into a Turbo Frame and only need the cards.
    render :page, layout: false if turbo_frame_request? && @search.cursor.present?
  end

  private
    def search_params
      params.permit(:purpose, :min_price, :max_price, :lat, :lng, :area, :radius_km, :owners_only, :sort, :cursor,
                    kinds: [], amenities: []).to_h
    end
end
