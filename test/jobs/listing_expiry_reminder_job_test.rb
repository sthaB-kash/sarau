require "test_helper"

class ListingExpiryReminderJobTest < ActiveJob::TestCase
  setup { listings(:baneshwor_room).update_columns(expires_at: 2.days.from_now, expiry_reminded_at: nil) }

  test "is off unless EXPIRY_REMINDERS is set" do
    assert_no_enqueued_jobs(only: SmsJob) { ListingExpiryReminderJob.perform_now }
  end

  test "texts the owner once, in their language" do
    with_env("EXPIRY_REMINDERS" => "true") do
      assert_enqueued_jobs(1, only: SmsJob) { ListingExpiryReminderJob.perform_now }
      assert_no_enqueued_jobs(only: SmsJob) { ListingExpiryReminderJob.perform_now }
    end
    assert listings(:baneshwor_room).reload.expiry_reminded_at
  end

  test "keeps the last 20% of the SMS budget for sign-in codes" do
    with_env("EXPIRY_REMINDERS" => "true", "SMS_DAILY_LIMIT" => "10") do
      8.times { UsageCounter.consume("sms_global", "all", limit: 10) }
      assert_no_enqueued_jobs(only: SmsJob) { ListingExpiryReminderJob.perform_now }
    end
  end

  test "renewing allows another reminder next time" do
    listings(:baneshwor_room).update_columns(expiry_reminded_at: Time.current)
    listings(:baneshwor_room).renew
    assert_nil listings(:baneshwor_room).reload.expiry_reminded_at
  end

  private
    def with_env(vars)
      old = vars.keys.to_h { [ _1, ENV[_1] ] }
      vars.each { ENV[_1] = _2 }
      yield
    ensure
      old.each { ENV[_1] = _2 }
    end
end
