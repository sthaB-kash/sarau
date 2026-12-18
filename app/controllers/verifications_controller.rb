# frozen_string_literal: true

# Step one of signing in: the user types their mobile number and we text them a
# code. The number is kept in the encrypted Rails session until step two.
class VerificationsController < ApplicationController
  # A burst limit per IP on top of the daily SMS limits in PostgreSQL. Kept loose,
  # because many Nepali users share one IP address.
  rate_limit to: 10, within: 5.minutes, only: :create, with: -> { redirect_to new_verification_path, alert: t("verifications.errors.ip_limit") }

  before_action :redirect_signed_in

  def new
  end

  def create
    phone = PhoneNumber.normalize(params[:phone])
    return render_error(:invalid_phone, status: :unprocessable_entity) unless phone

    error = PhoneVerification.deliver(phone:, ip: request.remote_ip)
    return render_error(error, status: :too_many_requests) if error && error != :too_soon

    session[:pending_phone] = phone
    redirect_to new_session_path, notice: (t("verifications.errors.too_soon") if error)
  end

  private
    def redirect_signed_in
      redirect_to home_path if signed_in?
    end

    def render_error(error, status:)
      flash.now[:alert] = t("verifications.errors.#{error}")
      render :new, status:
    end
end
