# frozen_string_literal: true

# Ban (create) or unban (destroy) a user. Admins only: banning acts on a whole
# account, and moderators handle reports and listings.
class Admin::Users::BansController < Admin::BaseController
  before_action :require_admin

  def create
    user = User.find(params[:user_id])
    return redirect_back_or_to(admin_moderation_path, alert: "Staff accounts cannot be banned here.") if user.staff?

    user.ban_by(current_user, reason:)
    redirect_back_or_to admin_moderation_path, notice: "Banned #{user.display_name}; their listings are hidden."
  end

  def destroy
    user = User.find(params[:user_id])
    user.unban_by(current_user, reason:)
    redirect_back_or_to admin_user_path(user), notice: "Unbanned #{user.display_name}.", status: :see_other
  end
end
