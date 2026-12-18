require "test_helper"
require "net/http"

# The public search API's contract. These tests describe behaviour only through
# HTTP and JSON, so they can run against any server, such as a future Go service:
#
#   SEARCH_API_URL=http://localhost:8080 bin/rails test test/api_contract
#
# The server must read a database loaded with the test fixtures. See
# docs/search_api.md, "Checking another server". Without SEARCH_API_URL the
# tests run against this Rails app in-process.
class SearchContractTest < ActionDispatch::IntegrationTest
  BANESHWOR = { lat: 27.6915, lng: 85.3420 }.freeze

  def search(params = {})
    if ENV["SEARCH_API_URL"]
      uri = URI.join(ENV["SEARCH_API_URL"], "/api/v1/search")
      uri.query = params.to_query
      http = Net::HTTP.get_response(uri)
      [ http.code.to_i, JSON.parse(http.body), http.to_hash.transform_values(&:first) ]
    else
      get "/api/v1/search", params: params
      [ response.status, response.parsed_body, response.headers.to_h.transform_keys(&:downcase) ]
    end
  end

  def titles(params)
    search(params)[1]["data"].map { |listing| listing["title"] }
  end

  test "returns active rentals nearest first by default" do
    status, body = search(BANESHWOR)
    assert_equal 200, status
    assert_equal [ "Sunny room near Baneshwor Chowk", "Two bedroom flat with parking",
                   "Cheap room for students in Koteshwor", "Quiet room behind Thamel" ], body["data"].map { _1["title"] }
    assert_equal({ "purpose" => "rent", "sort" => "nearest", "radius_km" => 5,
                   "origin" => { "lat" => 27.692, "lng" => 85.342 }, "count" => 4 }, body["meta"])
  end

  test "each result has the documented fields and nothing private" do
    listing = search(BANESHWOR)[1]["data"].first
    assert_equal %w[amenities area bedrooms distance_m expires_at id kind location photo poster_type price_npr
                    published_at purpose size_aana title urls], listing.keys.sort
    assert_equal %w[name_en name_ne slug], listing["area"].keys.sort
    assert_equal %w[400 900 1600], listing.dig("photo", "urls").keys
    assert_kind_of Integer, listing["distance_m"]
    assert_match %r{/ne/listings/\d+\z}, listing.dig("urls", "ne")
    %w[phone user_id owner exact_location description].each { |key| assert_not listing.key?(key), key }
  end

  test "shows only the shifted public point" do
    listing = search(BANESHWOR)[1]["data"].first
    assert_equal({ "lat" => 27.6918, "lng" => 85.3424 }, listing["location"])
  end

  test "sales only with purpose=sale" do
    assert_equal [ "Four aana land near the ring road" ], titles(BANESHWOR.merge(purpose: "sale"))
  end

  test "rejects an unknown purpose, sort or radius with 400" do
    [ { purpose: "lease" }, { sort: "random" }, { radius_km: 7 } ].each do |params|
      status, body = search(BANESHWOR.merge(params))
      assert_equal 400, status, params.inspect
      assert_equal "invalid_parameters", body["error"]
    end
  end

  test "filters" do
    assert_equal [ "Two bedroom flat with parking" ], titles(BANESHWOR.merge(kinds: [ "flat" ]))
    assert_equal [ "Sunny room near Baneshwor Chowk" ], titles(BANESHWOR.merge(radius_km: 1))
    assert_equal [ "Sunny room near Baneshwor Chowk" ], titles(BANESHWOR.merge(amenities: %w[water wifi]))
    assert_not_includes titles(BANESHWOR.merge(owners_only: true)), "Two bedroom flat with parking"
    assert_equal [ "Cheap room for students in Koteshwor", "Quiet room behind Thamel" ], titles(BANESHWOR.merge(max_price: 10_000))
  end

  test "sorts by price" do
    prices = search(BANESHWOR.merge(sort: "cheapest"))[1]["data"].map { _1["price_npr"] }
    assert_equal [ 8000, 9000, 12_000, 25_000 ], prices
  end

  test "pages with next_cursor until it is null" do
    seen = []
    cursor = nil
    loop do
      _, body = search(BANESHWOR.merge(radius_km: 10, limit: 2, cursor:).compact)
      seen.concat(body["data"].map { _1["id"] })
      cursor = body["next_cursor"]
      break unless cursor
    end
    assert_equal 5, seen.size
    assert_equal seen.uniq, seen
  end

  test "is publicly cacheable and sets no cookies" do
    _, _, headers = search(BANESHWOR)
    assert_match(/public/, headers["cache-control"])
    assert_nil headers["set-cookie"]
  end

  test "searches by area name" do
    assert_equal "Quiet room behind Thamel", titles(area: "thamel", radius_km: 1).first
  end
end
