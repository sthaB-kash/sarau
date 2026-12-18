require "test_helper"

class PhotoPurgeJobTest < ActiveJob::TestCase
  test "deletes every file under the photo's key" do
    PhotoStorage.upload("listings/test-purge/400.webp", "x", content_type: "image/webp")
    PhotoStorage.upload("listings/test-purge/og.jpg", "x", content_type: "image/jpeg")
    PhotoPurgeJob.perform_now("listings/test-purge")
    assert_not PhotoStorage.exist?("listings/test-purge/400.webp")
    assert_not PhotoStorage.exist?("listings/test-purge/og.jpg")
  end
end
