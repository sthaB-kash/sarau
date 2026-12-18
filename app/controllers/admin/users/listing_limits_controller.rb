# frozen_string_literal: true

# Moderators may raise (or lower) how many active listings a user can have.
class Admin::Users::ListingLimitsController < Admin::BaseController
  def update
    user = authorize User.find(params[:user_id]), :change_listing_limit?, policy_class: Admin::UserPolicy
    user.change_listing_limit_by(current_user, limit: params.require(:listing_limit).to_i, reason:)
    redirect_back_or_to admin_moderation_path, notice: "Listing limit for #{user.display_name} is now #{user.listing_limit}."
  rescue ActiveRecord::RecordInvalid => error
    redirect_back_or_to admin_moderation_path, alert: error.record.errors.full_messages.to_sentence
  end
end
