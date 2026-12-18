# frozen_string_literal: true

# Renters reporting a listing (scam, fake photos, already taken…).
class Listings::ReportsController < ApplicationController
  include ListingScoped

  require_sign_in
  rate_limit to: 10, within: 1.day, by: -> { current_user&.id }, only: :create,
             with: -> { render plain: t("listings.reports.create.rate_limited"), status: :too_many_requests }

  def new
    private_page
    @report = @listing.reports.build
  end

  def create
    @report = Report.file(listing: @listing, reporter: current_user, **report_params.to_h.symbolize_keys)
    private_page
    if @report.persisted?
      render :created
    else
      render :new, status: :unprocessable_entity
    end
  end

  private
    def report_params
      params.expect(report: %i[reason details])
    end
end
