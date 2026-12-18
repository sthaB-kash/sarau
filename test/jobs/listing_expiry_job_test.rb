require "test_helper"

class ListingExpiryJobTest < ActiveJob::TestCase
  test "expires active listings past their date and leaves the rest" do
    room = listings(:baneshwor_room)
    room.update_columns(expires_at: 1.minute.ago)
    ListingExpiryJob.perform_now
    assert room.reload.expired?
    assert listings(:thamel_room).reload.active?
    assert listings(:hidden_room).reload.hidden?
  end
end
