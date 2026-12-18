# frozen_string_literal: true

# The upload endpoint that replaces Active Storage's open direct-upload route.
# Only signed-in users may ask for a signed upload URL, and only for an image of
# at most 12 MB. The phone then uploads straight to the private bucket; Rails
# never handles the file.
#
# The request and response formats match Active Storage's, so the standard
# @rails/activestorage DirectUpload client works unchanged.
class PhotosController < ApplicationController
  include ActiveStorage::SetCurrent

  rate_limit to: 60, within: 1.hour, by: -> { current_user&.id || request.remote_ip }, only: :create,
             with: -> { render json: { error: "too_many_uploads" }, status: :too_many_requests }

  before_action :require_sign_in_json
  before_action :set_photo, only: %i[show destroy]

  def show
    render json: photo_json(@photo)
  end

  def create
    authorize Photo
    return render(json: { error: "invalid_file" }, status: :unprocessable_entity) unless acceptable_upload?

    photo = Photo.prepare_upload(user: current_user, **blob_params.to_h.symbolize_keys)
    blob = photo.original.blob
    render json: blob.as_json(root: false, methods: :signed_id).merge(
      photo: photo_json(photo),
      direct_upload: { url: blob.service_url_for_direct_upload, headers: blob.service_headers_for_direct_upload }
    )
  end

  def destroy
    @photo.destroy!
    head :no_content
  end

  private
    def require_sign_in_json
      head :unauthorized unless signed_in?
    end

    def set_photo
      @photo = authorize Photo.find(params[:id])
    end

    def blob_params
      params.expect(blob: %i[filename byte_size checksum content_type])
    end

    def acceptable_upload?
      blob_params[:byte_size].to_i.between?(1, Photo::MAX_BYTES) && Photo::CONTENT_TYPES.include?(blob_params[:content_type])
    end

    def photo_json(photo)
      { id: photo.id, status: photo.status, url: (photo.url(400) if photo.ready?), placeholder: photo.placeholder }
    end
end
