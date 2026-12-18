# frozen_string_literal: true

# GET /api/v1/search: the public search as JSON. The format is documented in
# docs/search_api.md and pinned by test/api_contract, so a future Go service can
# be checked against the same tests.
class Api::V1::SearchesController < Api::BaseController
  def show
    @search = ListingSearch.new(search_params)
    @result = @search.results
    expires_in ListingSearch::CACHE_TTL, public: true, "s-maxage": 60
  end

  private
    def search_params
      params.permit(:purpose, :min_price, :max_price, :lat, :lng, :area, :radius_km, :owners_only, :sort, :cursor,
                    :limit, kinds: [], amenities: []).to_h
    end
end
