# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Home page" do
  before { get home_path(locale: "en") }

  it "shows a search card with area and type pickers" do
    expect(html).to have_css("form[action='#{search_path(locale: 'en')}'] select[name=area]")
    expect(html).to have_css("form select[name='kinds[]'] option", count: Listing::KINDS.size + 1)
  end

  it "shows the latest listings" do
    expect(html).to have_css("#latest-heading")
    expect(response.body).to include(listings(:baneshwor_room).title)
  end

  it "links to every area" do
    Area.find_each { |area| expect(html).to have_css("a[href*='area=#{area.slug}']") }
  end

  it "counts live listings in each area and in total" do
    count = PublicListing.where(area: areas(:baneshwor)).count
    label = I18n.t("home.listing_count", count:, locale: :en)

    expect(html).to have_css("a[href*='area=baneshwor']", text: label)
    expect(html).to have_css("dd", text: PublicListing.count.to_s)
  end

  it "opens land as a search for sale and rooms as a search for rent" do
    expect(html).to have_css("a[href*='purpose=sale'][href*='kinds%5B%5D=land']")
    expect(html).to have_css("a[href*='purpose=rent'][href*='kinds%5B%5D=room']")
  end
end
