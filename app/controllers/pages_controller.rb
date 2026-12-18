# frozen_string_literal: true

# Static pages: terms, privacy and safety, in both languages.
class PagesController < ApplicationController
  PAGES = %w[terms privacy safety].freeze

  def show
    page = params[:page].presence_in(PAGES) or raise ActionController::RoutingError, "Not found"
    public_page(browser_ttl: 1.hour)
    render "pages/#{page}"
  end
end
