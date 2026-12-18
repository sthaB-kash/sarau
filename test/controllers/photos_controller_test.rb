require "test_helper"

class PhotosControllerTest < ActionDispatch::IntegrationTest
  def blob_params(byte_size: 40_122, content_type: "image/jpeg")
    { blob: { filename: "room.jpg", byte_size:, checksum: Digest::MD5.base64digest("x"), content_type: } }
  end

  test "refuses upload URLs to visitors who are not signed in" do
    post photos_path, params: blob_params, as: :json
    assert_response :unauthorized
    assert_no_difference(-> { ActiveStorage::Blob.count }) { post photos_path, params: blob_params, as: :json }
  end

  test "Active Storage's open direct-upload route does not exist" do
    post "/rails/active_storage/direct_uploads", params: blob_params, as: :json
    assert_response :not_found
  end

  test "gives a signed-in user a short-lived URL for the private bucket" do
    sign_in_as(users(:owner))
    assert_difference -> { users(:owner).photos.count } do
      post photos_path, params: blob_params, as: :json
    end
    assert_response :success

    json = response.parsed_body
    assert_match %r{/rails/active_storage/disk/}, json.dig("direct_upload", "url")
    assert_equal "pending", json.dig("photo", "status")
    assert_equal "originals", Photo.last.original.blob.service_name
  end

  test "refuses files over 12 MB and files that are not images" do
    sign_in_as(users(:owner))
    post photos_path, params: blob_params(byte_size: 13.megabytes), as: :json
    assert_response :unprocessable_entity
    post photos_path, params: blob_params(content_type: "application/pdf"), as: :json
    assert_response :unprocessable_entity
  end

  test "refuses banned users" do
    sign_in_as(users(:owner))
    users(:owner).update!(banned_at: Time.current)
    post photos_path, params: blob_params, as: :json
    assert_response :forbidden
  end

  test "starts processing only after the file has been uploaded" do
    sign_in_as(users(:owner))
    post photos_path, params: blob_params, as: :json
    photo = Photo.find(response.parsed_body.dig("photo", "id"))

    post photo_processing_path(photo), as: :json
    assert_response :unprocessable_entity

    photo.original.blob.upload(file_fixture("phone_photo.jpg").open)
    assert_enqueued_with(job: PhotoProcessingJob, queue: "photos") do
      post photo_processing_path(photo), as: :json
    end
    assert_response :accepted
  end

  test "only the uploader can see or delete a photo" do
    photo = users(:owner).photos.create!
    sign_in_as(users(:renter))
    get photo_path(photo), as: :json
    assert_response :forbidden
    delete photo_path(photo), as: :json
    assert_response :forbidden
    assert Photo.exists?(photo.id)
  end

  test "the uploader can delete their photo and its files" do
    photo = users(:owner).photos.create!
    sign_in_as(users(:owner))
    assert_enqueued_with(job: PhotoPurgeJob, args: [ photo.storage_key ]) do
      delete photo_path(photo), as: :json
    end
    assert_response :no_content
  end
end
