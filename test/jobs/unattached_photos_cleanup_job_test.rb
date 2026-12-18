require "test_helper"

class UnattachedPhotosCleanupJobTest < ActiveJob::TestCase
  test "deletes photos never attached to a listing after 24 hours" do
    stale = users(:owner).photos.create!(created_at: 25.hours.ago)
    fresh = users(:owner).photos.create!(created_at: 2.hours.ago)

    UnattachedPhotosCleanupJob.perform_now

    assert_not Photo.exists?(stale.id)
    assert Photo.exists?(fresh.id)
  end
end
