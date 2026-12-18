# frozen_string_literal: true

# The phone calls this when its upload has finished, so processing starts right
# away instead of waiting for the listing form to be submitted.
class Photos::ProcessingsController < ApplicationController
  def create
    return head(:unauthorized) unless signed_in?

    photo = authorize Photo.find(params[:photo_id]), :update?
    if photo.uploaded
      head :accepted
    else
      render json: { error: "upload_missing" }, status: :unprocessable_entity
    end
  end
end
