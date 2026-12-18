require "test_helper"

class ListingSearchTest < ActiveSupport::TestCase
  BANESHWOR = { lat: 27.6915, lng: 85.3420 }.freeze

  def titles(**params)
    ListingSearch.new(**params).results.listings.map(&:title)
  end

  def ids(**params)
    ListingSearch.new(**params).results.listings.map(&:id)
  end

  test "finds nearby rentals, nearest first, within the default 5 km" do
    assert_equal [ listings(:baneshwor_room), listings(:baneshwor_flat), listings(:koteshwor_room), listings(:thamel_room) ].map(&:id),
                 ids(**BANESHWOR)
  end

  test "never returns expired, taken or hidden listings" do
    found = ids(**BANESHWOR, radius_km: 10)
    %i[expired_room taken_flat hidden_room].each { |name| assert_not_includes found, listings(name).id }
  end

  test "defaults to rent and never mixes in sales" do
    assert_not_includes ids(**BANESHWOR, radius_km: 10), listings(:koteshwor_land).id
    assert_equal [ listings(:koteshwor_land).id ], ids(**BANESHWOR, purpose: "sale")
  end

  test "rejects anything other than rent or sale" do
    assert_raises(ActiveModel::ValidationError) { ListingSearch.new(purpose: "lease").results }
  end

  test "limits by distance" do
    assert_equal [ listings(:baneshwor_room).id ], ids(**BANESHWOR, radius_km: 1)
    assert_includes ids(**BANESHWOR, radius_km: 10), listings(:bhaktapur_house).id
  end

  test "the radius is a circle: diagonal listings just inside count, just outside do not" do
    origin = { lat: 27.6915, lng: 85.3420 }
    inside = place_at(origin, metres: 2_960, bearing: 45)
    outside = place_at(origin, metres: 3_040, bearing: 225)

    ids = ListingSearch.new(**origin, radius_km: 3, limit: 50).results.listings.map(&:id)
    assert_includes ids, inside.id
    assert_not_includes ids, outside.id
  end

  test "only allows 1, 3, 5 or 10 km" do
    assert_raises(ActiveModel::ValidationError) { ListingSearch.new(**BANESHWOR, radius_km: 50).results }
  end

  test "measures distance from the shifted public point" do
    listing = ListingSearch.new(**BANESHWOR, radius_km: 1).results.listings.first
    assert_in_delta 45, listing.distance_m, 5
  end

  test "searches around an area's centre" do
    assert_equal listings(:thamel_room).id, ids(area: "thamel", radius_km: 1).first
  end

  test "filters by type, price, amenities and owner" do
    assert_equal [ listings(:baneshwor_flat).id ], ids(**BANESHWOR, kinds: [ "flat" ])
    assert_equal [ listings(:koteshwor_room).id, listings(:thamel_room).id ], ids(**BANESHWOR, max_price: 10_000)
    assert_equal [ listings(:baneshwor_flat).id ], ids(**BANESHWOR, min_price: 20_000)
    assert_equal [ listings(:baneshwor_room).id ], ids(**BANESHWOR, amenities: %w[water wifi])
    assert_not_includes ids(**BANESHWOR, owners_only: true), listings(:baneshwor_flat).id
  end

  test "ignores unknown kinds and amenities" do
    assert_equal ids(**BANESHWOR), ids(**BANESHWOR, kinds: [ "castle" ], amenities: [ "moat" ])
  end

  test "sorts by newest or cheapest" do
    assert_equal listings(:baneshwor_room).id, ids(**BANESHWOR, sort: "newest").first
    assert_equal [ 8000, 9000, 12_000, 25_000 ], ListingSearch.new(**BANESHWOR, sort: "cheapest").results.listings.map(&:price_npr)
  end

  test "sorts by newest across the valley when there is no location" do
    assert_equal "newest", ListingSearch.new.effective_sort
    assert_includes ids, listings(:bhaktapur_house).id
  end

  test "pages with a cursor, without repeats or gaps, in every sort order" do
    %w[nearest newest cheapest].each do |sort|
      all = ids(**BANESHWOR, radius_km: 10, sort:)
      seen = []
      cursor = nil
      loop do
        result = ListingSearch.new(**BANESHWOR, radius_km: 10, sort:, limit: 2, cursor:).results
        seen.concat(result.listings.map(&:id))
        cursor = result.next_cursor
        break unless cursor
      end
      assert_equal all, seen, sort
    end
  end

  test "ignores a broken cursor" do
    assert_equal ids(**BANESHWOR), ids(**BANESHWOR, cursor: "not-a-cursor")
  end

  test "never exposes phone numbers, owners or exact locations" do
    columns = PublicListing.column_names
    %w[location user_id phone description status].each { |column| assert_not_includes columns, column }
  end

  test "rounds coordinates to about 100 m before using them" do
    search = ListingSearch.new(lat: 27.691549, lng: 85.342049)
    assert_equal [ 27.692, 85.342 ], [ search.lat, search.lng ]
    assert_includes search.cache_key, "lat=27.692"
  end

  test "rejects a location outside the valley" do
    assert_raises(ActiveModel::ValidationError) { ListingSearch.new(lat: 28.2, lng: 83.98).results }
  end

  test "suggests a wider distance and knows when filters are on" do
    search = ListingSearch.new(**BANESHWOR, radius_km: 3, kinds: [ "shop" ])
    assert search.results.empty?
    assert_equal 5, search.wider_radius_km
    assert search.filtered?
  end

  test "caches results briefly" do
    search = ListingSearch.new(**BANESHWOR)
    search.results
    listings(:baneshwor_room).update_columns(status: "taken")
    assert_includes ListingSearch.new(**BANESHWOR).results.listings.map(&:id), listings(:baneshwor_room).id
    travel ListingSearch::CACHE_TTL + 1.second do
      assert_not_includes ListingSearch.new(**BANESHWOR).results.listings.map(&:id), listings(:baneshwor_room).id
    end
  end

  private
    # Moves the room fixture so its public point is +metres+ from +origin+ on
    # +bearing+ degrees, and returns a fresh copy of it.
    def place_at(origin, metres:, bearing:)
      d = metres / Geo::EARTH_RADIUS_M
      b = Geo.radians(bearing)
      lat1 = Geo.radians(origin[:lat])
      lng1 = Geo.radians(origin[:lng])
      lat2 = Math.asin((Math.sin(lat1) * Math.cos(d)) + (Math.cos(lat1) * Math.sin(d) * Math.cos(b)))
      lng2 = lng1 + Math.atan2(Math.sin(b) * Math.sin(d) * Math.cos(lat1), Math.cos(d) - (Math.sin(lat1) * Math.sin(lat2)))
      point = Geo.point(lat: Geo.degrees(lat2), lng: Geo.degrees(lng2))
      listing = listings(:baneshwor_room).dup
      listing.title = "Placed #{bearing}"
      listing.save!(validate: false)
      listing.update_columns(public_location: point, location: point)
      listing
    end
end
