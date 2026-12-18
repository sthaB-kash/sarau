require "test_helper"

class PagesControllerTest < ActionDispatch::IntegrationTest
  test "terms, privacy and safety exist in both languages, marked as drafts" do
    %w[ne en].each do |locale|
      %i[terms_page_path privacy_page_path safety_page_path].each do |helper|
        get send(helper, locale:)
        assert_response :success
        assert_select "[role=note]", text: I18n.t("pages.draft_notice", locale:)
        assert_select "html[lang=#{locale}]"
      end
    end
  end

  test "the safety page warns never to pay before visiting" do
    get safety_page_path(locale: "en")
    assert_match "Never pay anything before you have visited the place", response.body
    get safety_page_path(locale: "ne")
    assert_match "नहेरी", response.body
  end
end
