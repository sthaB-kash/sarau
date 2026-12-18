# frozen_string_literal: true

# Small helpers for points on the map. Coordinates are WGS84 (SRID 4326) and
# stored as PostGIS geography, so distances come back in metres.
module Geo
  FACTORY = RGeo::Geographic.spherical_factory(srid: 4326)
  EARTH_RADIUS_M = 6_371_000.0

  # Roughly the Kathmandu Valley, with a margin. Pins outside it are rejected.
  VALLEY = { lat: 27.55..27.85, lng: 85.15..85.60 }.freeze

  module_function

  def point(lat:, lng:)
    FACTORY.point(Float(lng), Float(lat))
  end

  def in_valley?(lat:, lng:)
    VALLEY[:lat].cover?(Float(lat)) && VALLEY[:lng].cover?(Float(lng))
  rescue ArgumentError, TypeError
    false
  end

  # A point between +min+ and +max+ metres from +origin+ in a random direction.
  # Listings show this instead of the exact pin, so a house cannot be found from
  # the public map.
  def shift(origin, min: 100, max: 150)
    distance = rand(min.to_f..max.to_f) / EARTH_RADIUS_M
    bearing = rand * 2 * Math::PI
    lat1 = radians(origin.y)
    lng1 = radians(origin.x)
    lat2 = Math.asin((Math.sin(lat1) * Math.cos(distance)) + (Math.cos(lat1) * Math.sin(distance) * Math.cos(bearing)))
    lng2 = lng1 + Math.atan2(Math.sin(bearing) * Math.sin(distance) * Math.cos(lat1),
                             Math.cos(distance) - (Math.sin(lat1) * Math.sin(lat2)))
    FACTORY.point(degrees(lng2), degrees(lat2))
  end

  # Rounds to 3 decimal places (about 110 m north-south), the same precision the
  # browser sends, so cache keys and logs never hold an exact position.
  def round(value)
    Float(value).round(3)
  end

  def radians(degrees) = degrees * Math::PI / 180
  def degrees(radians) = radians * 180 / Math::PI
end
