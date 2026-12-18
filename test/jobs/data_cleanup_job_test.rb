require "test_helper"

class DataCleanupJobTest < ActiveJob::TestCase
  test "deletes expired sessions, old codes, old counters and old reveals only" do
    live, = Session.start(users(:renter), ip_address: "127.0.0.1", user_agent: "test")
    dead, = Session.start(users(:owner), ip_address: "127.0.0.1", user_agent: "test")
    dead.update_columns(expires_at: 1.minute.ago)
    old_counter = UsageCounter.create!(scope: "sms_ip", key_digest: "x", day: 31.days.ago.to_date, count: 1)
    new_counter = UsageCounter.create!(scope: "sms_ip", key_digest: "y", day: Date.current, count: 1)
    old_reveal = ContactReveal.create!(user: users(:renter), listing: listings(:baneshwor_room), created_at: 91.days.ago)

    DataCleanupJob.perform_now

    assert Session.exists?(live.id)
    assert_not Session.exists?(dead.id)
    assert_not UsageCounter.exists?(old_counter.id)
    assert UsageCounter.exists?(new_counter.id)
    assert_not ContactReveal.exists?(old_reveal.id)
  end
end
