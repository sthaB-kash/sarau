# frozen_string_literal: true

require "rails_helper"

RSpec.describe "Header" do
  describe "links" do
    before { get home_path(locale: "en") }

    it "offers sign in, shown until the browser knows the visitor is signed in" do
      expect(html).to have_css(
        "header a[href='#{new_verification_path(locale: 'en')}'][data-auth-nav-target=signedOut]"
      )
    end

    it "keeps the account link hidden until the browser knows the visitor is signed in" do
      expect(html).to have_css(
        "header a[href='#{account_path(locale: 'en')}'][data-auth-nav-target=signedIn][hidden]", visible: :hidden
      )
    end

    it "offers posting a listing" do
      expect(html).to have_css("header a[href='#{new_listing_path(locale: 'en')}']", text: "Post a listing")
    end
  end

  describe "signed-in hint cookie" do
    before { sign_in_as(users(:renter)) }

    it "is set on sign in, readable by the header script and holds no secret" do
      hint = set_cookie_lines.find { |line| line.start_with?("signed_in=") }

      expect(hint).to start_with("signed_in=1;")
      expect(hint).not_to match(/httponly/i)
    end

    it "is removed on sign out" do
      delete session_path(locale: "en")

      expect(cookies[:signed_in]).to be_blank
    end
  end
end
