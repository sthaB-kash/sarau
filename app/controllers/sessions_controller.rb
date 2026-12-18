# frozen_string_literal: true

# Step two of signing in: the user types the code we texted. Also signs out.
class SessionsController < ApplicationController
  before_action :require_pending_phone, only: %i[new create]

  def new
  end

  def create
    unless PhoneVerification.confirm(phone: @phone, code: params[:code])
      flash.now[:alert] = t("sessions.wrong_code")
      return render :new, status: :unprocessable_entity
    end

    user = User.sign_in_with(@phone)
    return redirect_to new_verification_path, alert: t("sessions.banned") if user.banned?

    return_to = session[:return_to]
    start_session_for(user)
    session[:return_to] = return_to
    redirect_to after_sign_in_path, notice: t("sessions.signed_in")
  end

  def destroy
    end_session
    redirect_to home_path, notice: t("sessions.signed_out"), status: :see_other
  end

  private
    def require_pending_phone
      @phone = session[:pending_phone]
      redirect_to new_verification_path unless @phone
    end
end
