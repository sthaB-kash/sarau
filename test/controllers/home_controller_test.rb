require "test_helper"

class HomeControllerTest < ActionDispatch::IntegrationTest
  setup { Rails.cache.clear }

  test "shows the search card, latest listings and every area" do
    get home_path(locale: "en")

    assert_response :success
    assert_select "form[action=?] select[name=area]", search_path(locale: "en")
    assert_select "form select[name='kinds[]'] option", Listing::KINDS.size + 1
    assert_select "#latest-heading"
    assert_match listings(:baneshwor_room).title, response.body
    Area.find_each { |area| assert_select "a[href*='area=#{area.slug}']" }
  end

  test "counts live listings by area and by kind" do
    get home_path(locale: "en")

    count = PublicListing.where(area: areas(:baneshwor)).count
    assert_select "a[href*='area=baneshwor']", text: /#{I18n.t('home.listing_count', count:, locale: :en)}/
    assert_select "dd", text: PublicListing.count.to_s
  end

  test "land opens a search for sale and rooms a search for rent" do
    get home_path(locale: "en")

    assert_select "a[href*='purpose=sale'][href*='kinds%5B%5D=land']"
    assert_select "a[href*='purpose=rent'][href*='kinds%5B%5D=room']"
  end
end
