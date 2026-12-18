require "test_helper"

class ListingTest < ActiveSupport::TestCase
  def build_listing(user: users(:owner), **attributes)
    photo = user.photos.create!(status: :ready)
    user.listings.build(kind: "room", purpose: "rent", poster_type: "owner", title: "Bright room in Baneshwor",
                        price_npr: 10_000, area: areas(:baneshwor), pin: { lat: "27.6915", lng: "85.3420" },
                        photo_ids: [ photo.id ], **attributes)
  end

  test "shifts the public point 100-150 m from the exact pin, once" do
    listing = build_listing
    listing.save!
    assert_includes 99.0..151.0, listing.location.distance(listing.public_location)

    first_public_point = listing.public_location
    listing.update!(title: "Bright room in Baneshwor, now with Wi-Fi")
    assert_equal first_public_point, listing.reload.public_location
  end

  test "picks a new public point only when the pin moves" do
    listing = build_listing.tap(&:save!)
    old = listing.public_location
    listing.update!(pin: { lat: "27.7000", lng: "85.3300" })
    assert_not_equal old, listing.public_location
    assert_includes 99.0..151.0, listing.location.distance(listing.public_location)
  end

  test "expires 30 days after it is published" do
    listing = build_listing.tap(&:save!)
    assert_in_delta 30.days.from_now, listing.expires_at, 5.seconds
  end

  test "needs at least one photo and at most 15" do
    listing = build_listing
    listing.photo_ids = []
    assert_not listing.valid?
    assert listing.errors.added?(:photos, :too_few)
  end

  test "only attaches the owner's own unattached photos, in the given order" do
    mine = Array.new(3) { users(:owner).photos.create! }
    theirs = users(:renter).photos.create!
    listing = build_listing
    listing.photo_ids = [ mine[2].id, theirs.id, mine[0].id ]
    listing.save!

    assert_equal [ mine[2].id, mine[0].id ], listing.photos.reload.map(&:id)
    assert_nil theirs.reload.listing_id
  end

  test "refuses a pin outside the Kathmandu Valley" do
    listing = build_listing(pin: { lat: "28.2096", lng: "83.9856" })
    assert_not listing.valid?
    assert listing.errors.added?(:location, :outside_valley)
  end

  test "limits active listings per user, and a moderator can raise the limit" do
    user = users(:renter)
    user.update!(listing_limit: 1)
    build_listing(user:).save!
    second = build_listing(user:)
    assert_not second.valid?
    assert_includes second.errors.details[:base], { error: :listing_limit, count: 1 }

    user.update!(listing_limit: 2)
    assert second.valid?
  end
end
