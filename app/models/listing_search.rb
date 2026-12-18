# frozen_string_literal: true

# All public search logic lives here, and nowhere else. It reads only the
# public_listings view, so it can never return a phone number or an exact pin.
#
# Pagination uses a cursor (the last row's sort value and id), never OFFSET, so
# deep pages cost the same as the first and new listings do not shift pages.
#
#   ListingSearch.new(purpose: "rent", lat: 27.69, lng: 85.34, radius_km: 3).results
class ListingSearch
  include ActiveModel::Model
  include ActiveModel::Attributes

  PURPOSES = %w[rent sale].freeze
  SORTS = %w[nearest newest cheapest].freeze
  RADII_KM = [ 1, 3, 5, 10 ].freeze
  DEFAULT_RADIUS_KM = 5
  PER_PAGE = 20
  CACHE_TTL = 45.seconds

  Result = Data.define(:listings, :next_cursor) do
    def empty? = listings.empty?
  end

  attribute :purpose, :string, default: "rent"
  attribute :kinds, default: -> { [] }
  attribute :min_price, :integer
  attribute :max_price, :integer
  attribute :lat, :float
  attribute :lng, :float
  attribute :area, :string
  attribute :radius_km, :integer
  attribute :amenities, default: -> { [] }
  attribute :owners_only, :boolean, default: false
  attribute :sort, :string
  attribute :cursor, :string
  attribute :limit, :integer, default: PER_PAGE

  validates :purpose, inclusion: { in: PURPOSES }
  validates :sort, inclusion: { in: SORTS }, allow_nil: true
  validates :radius_km, inclusion: { in: RADII_KM }, allow_nil: true
  validates :limit, numericality: { in: 1..50 }
  validate :origin_in_valley

  def initialize(attributes = {})
    super(attributes.to_h.symbolize_keys.slice(*self.class.attribute_names.map(&:to_sym)))
    normalize
  end

  # The search's results, cached briefly in Solid Cache. Coordinates are already
  # rounded to ~100 m, so nearby visitors share cache entries.
  def results
    raise ActiveModel::ValidationError, self unless valid?

    Rails.cache.fetch(cache_key, expires_in: CACHE_TTL) { run }
  end

  def origin?
    !lat.nil? && !lng.nil?
  end

  # The query behind one page of results. perf:explain runs EXPLAIN on it.
  def relation
    raise ActiveModel::ValidationError, self unless valid?

    paginate(filtered_scope).limit(limit + 1)
  end

  def effective_sort
    sort || (origin? ? "nearest" : "newest")
  end

  def effective_radius_km
    radius_km || DEFAULT_RADIUS_KM if origin?
  end

  # For the empty state: the next distance up, if there is one.
  def wider_radius_km
    RADII_KM.find { |radius| radius > effective_radius_km.to_i } if origin?
  end

  def filtered?
    kinds.any? || amenities.any? || owners_only || min_price.present? || max_price.present?
  end

  def area_record
    @area_record ||= Area.find_by(slug: area) if area.present?
  end

  # The search as URL params, for links that change one thing (sort, radius, page).
  def to_params(**overrides)
    {
      purpose:, kinds: kinds.presence, min_price:, max_price:, area: area.presence,
      lat: (lat unless area_record), lng: (lng unless area_record), radius_km: effective_radius_km,
      amenities: amenities.presence, owners_only: (owners_only || nil), sort:
    }.merge(overrides).compact
  end

  def cache_key
    [ "listing_search/v1", *to_params.sort.map { |key, value| "#{key}=#{Array(value).join(',')}" }, "limit=#{limit}",
      "cursor=#{cursor}" ].join("/")
  end

  private
    def normalize
      self.purpose = purpose.to_s.presence || "rent"
      self.kinds = Array(kinds).map(&:to_s) & Listing::KINDS
      self.amenities = Array(amenities).map(&:to_s) & Listing::AMENITIES
      self.min_price = nil unless min_price.to_i.positive?
      self.max_price = nil unless max_price.to_i.positive?
      self.sort = sort.presence
      if area_record
        self.lat = area_record.lat
        self.lng = area_record.lng
      end
      self.lat = Geo.round(lat) if lat
      self.lng = Geo.round(lng) if lng
      self.sort = nil if sort == "nearest" && !origin?
    end

    def origin_in_valley
      return unless lat || lng
      return if origin? && Geo.in_valley?(lat:, lng:)

      errors.add(:base, :outside_valley, message: "location must be in the Kathmandu Valley")
    end

    def run
      rows = relation.to_a
      page = rows.first(limit)
      Result.new(listings: page, next_cursor: (encode_cursor(page.last) if rows.size > limit))
    end

    def filtered_scope
      scope = PublicListing.where(purpose:)
      scope = scope.where(kind: kinds) if kinds.any?
      scope = scope.where(price_npr: min_price..) if min_price
      scope = scope.where(price_npr: ..max_price) if max_price
      scope = scope.where("amenities @> ARRAY[?]::varchar[]", amenities) if amenities.any?
      scope = scope.where(poster_type: "owner") if owners_only
      return scope.select("public_listings.*") unless origin?

      # A bounding-box test the GiST index can use, then the exact sphere
      # distance. Not ST_DWithin: PostGIS estimates it at a handful of rows when
      # there are thousands, and the planner then sorts every match instead of
      # walking the index nearest-first (27 ms against 0.3 ms on 100,000 listings).
      scope.where("public_location && ST_GeogFromText(?)", envelope_wkt)
           .where("(public_location <-> ST_GeogFromText(?)) <= ?", origin_wkt, radius_m)
           .select("public_listings.*", distance_sql("AS distance_m"))
    end

    # Keyset pagination for each sort order. The cursor holds the last row's sort
    # value and id; rows strictly after that pair come next.
    def paginate(scope)
      value, id = decode_cursor
      case effective_sort
      when "nearest"
        # Distance alone, so the index supplies the order (a second sort key
        # stops that). Public points are randomly shifted, so two listings at
        # exactly the same distance do not happen in practice; the cursor still
        # carries the id to break such a tie.
        scope = scope.where("(public_location <-> ST_GeogFromText(?), id) > (?, ?)", origin_wkt, value, id) if id
        scope.order(Arel.sql(distance_sql))
      when "cheapest"
        scope = scope.where("(price_npr, id) > (?, ?)", value, id) if id
        scope.order(:price_npr, :id)
      else
        scope = scope.where("(published_at, id) < (?, ?)", Time.iso8601(value.to_s), id) if id
        scope.order(published_at: :desc, id: :desc)
      end
    rescue ArgumentError
      scope.none
    end

    def origin_wkt
      "SRID=4326;POINT(#{lng} #{lat})"
    end

    def radius_m
      effective_radius_km * 1000
    end

    # A box around the search circle, 2% + 50 m wider so the curved edges of a
    # geography polygon never cut a corner of the circle.
    def envelope_wkt
      margin = (radius_m * 1.02) + 50
      dlat = Geo.degrees(margin / Geo::EARTH_RADIUS_M)
      dlng = dlat / Math.cos(Geo.radians(lat))
      w, e, s, n = lng - dlng, lng + dlng, lat - dlat, lat + dlat
      "SRID=4326;POLYGON((#{w} #{s}, #{e} #{s}, #{e} #{n}, #{w} #{n}, #{w} #{s}))"
    end

    # Sphere distance with the KNN operator, so ORDER BY can walk the GiST index.
    def distance_sql(suffix = nil)
      PublicListing.sanitize_sql_array([ "(public_location <-> ST_GeogFromText(?)) #{suffix}", origin_wkt ])
    end

    def encode_cursor(row)
      value = case effective_sort
      when "nearest" then row[:distance_m].to_f
      when "cheapest" then row.price_npr
      else row.published_at.utc.iso8601(6)
      end
      Base64.urlsafe_encode64([ effective_sort, value, row.id ].to_json, padding: false)
    end

    def decode_cursor
      return [ nil, nil ] if cursor.blank?

      sort, value, id = JSON.parse(Base64.urlsafe_decode64(cursor))
      sort == effective_sort && id.is_a?(Integer) ? [ value, id ] : [ nil, nil ]
    rescue ArgumentError, JSON::ParserError, TypeError
      [ nil, nil ]
    end
end
