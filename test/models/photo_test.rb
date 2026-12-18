require "test_helper"

class PhotoTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  test "gets a random storage key" do
    photo = users(:owner).photos.create!
    assert_match %r{\Alistings/\h{8}-}, photo.storage_key
  end

  test "builds CDN URLs and a srcset for lazy loading" do
    photo = users(:owner).photos.create!
    assert_equal "/photos/#{photo.storage_key}/900.webp", photo.url
    assert_equal 3, photo.srcset.split(", ").size
    assert_includes photo.srcset, "400.webp 400w"
  end

  test "uses PHOTOS_PUBLIC_URL for the CDN host" do
    ENV["PHOTOS_PUBLIC_URL"] = "https://photos.example.com/"
    photo = users(:owner).photos.create!
    assert_equal "https://photos.example.com/#{photo.storage_key}/400.webp", photo.url(400)
  ensure
    ENV.delete("PHOTOS_PUBLIC_URL")
  end

  test "deleting a photo deletes its files" do
    photo = users(:owner).photos.create!
    assert_enqueued_with(job: PhotoPurgeJob, args: [ photo.storage_key ]) { photo.destroy! }
  end
end
