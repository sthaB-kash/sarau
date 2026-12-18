require "test_helper"

class GeoTest < ActiveSupport::TestCase
  test "shifts a point between 100 and 150 metres" do
    origin = Geo.point(lat: 27.7, lng: 85.32)
    50.times do
      shifted = Geo.shift(origin)
      assert_includes 99.0..151.0, origin.distance(shifted)
    end
  end

  test "knows the Kathmandu Valley" do
    assert Geo.in_valley?(lat: 27.7, lng: 85.32)
    assert_not Geo.in_valley?(lat: 28.2, lng: 83.98)
    assert_not Geo.in_valley?(lat: "x", lng: nil)
  end

  test "rounds coordinates to about 100 metres" do
    assert_equal 27.712, Geo.round(27.71249)
  end
end
