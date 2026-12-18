# frozen_string_literal: true

# The moderation queue: reported listings first, each with its photos, the
# reasons given and the owner's history, on one screen.
class Admin::ModerationsController < Admin::BaseController
  PER_PAGE = 10

  def show
    authorize Listing, :moderate?, policy_class: Admin::ListingPolicy
    @page = [ params[:page].to_i, 1 ].max
    reported = Listing.joins(:reports).merge(Report.open).group(:id)
                      .select("listings.*, COUNT(reports.id) AS open_reports_count, MIN(reports.created_at) AS first_reported_at")
                      .order("open_reports_count DESC, first_reported_at ASC")
    @listings = reported.limit(PER_PAGE + 1).offset((@page - 1) * PER_PAGE)
                        .includes(:area, :photos, reports: :reporter, user: :listings).to_a
    @next_page = @listings.size > PER_PAGE
    @listings = @listings.first(PER_PAGE)
    @owner_history = AdminAction.where(target_type: "User", target_id: @listings.map(&:user_id)).newest_first.group_by(&:target_id)
  end
end
