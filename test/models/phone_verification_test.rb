require "test_helper"

class PhoneVerificationTest < ActiveSupport::TestCase
  include ActiveJob::TestHelper

  PHONE = "+9779812345678".freeze

  def deliver(phone: PHONE, ip: "203.0.113.1")
    PhoneVerification.deliver(phone:, ip:).tap { perform_enqueued_jobs(only: SmsJob) }
  end

  def sent_code
    Sms::TestDelivery.deliveries.last.body[/\d{6}/]
  end

  test "texts a 6-digit code and stores only digests" do
    assert_nil deliver
    assert_equal PHONE, Sms::TestDelivery.deliveries.last.to

    verification = PhoneVerification.last
    assert_not_includes verification.code_digest, sent_code
    assert_not_equal PHONE, verification.phone_digest
  end

  test "confirms the right code once" do
    deliver
    code = sent_code
    assert PhoneVerification.confirm(phone: PHONE, code:)
    assert_not PhoneVerification.confirm(phone: PHONE, code:)
  end

  test "accepts the code typed in Devanagari digits" do
    deliver
    assert PhoneVerification.confirm(phone: PHONE, code: sent_code.tr("0-9", "०-९"))
  end

  test "expires after 5 minutes" do
    deliver
    code = sent_code
    travel 6.minutes do
      assert_not PhoneVerification.confirm(phone: PHONE, code:)
    end
  end

  test "allows only 5 attempts, even with the right code afterwards" do
    deliver
    code = sent_code
    5.times { assert_not PhoneVerification.confirm(phone: PHONE, code: "000000") }
    assert_not PhoneVerification.confirm(phone: PHONE, code:)
  end

  test "asks the user to wait before sending another code" do
    deliver
    assert_equal :too_soon, deliver
  end

  test "limits codes per phone per day" do
    PhoneVerification::PHONE_DAILY_LIMIT.times do |i|
      travel_to(Time.current.beginning_of_day + 1.hour + (i * 2).minutes) { assert_nil deliver }
    end
    travel_to(Time.current.beginning_of_day + 3.hours) { assert_equal :phone_limit, deliver }
  end

  test "limits codes per IP, generously" do
    PhoneVerification::IP_DAILY_LIMIT.times { |i| UsageCounter.consume("sms_ip", "203.0.113.1", limit: 1000) }
    assert_equal :ip_limit, deliver
    assert_nil deliver(phone: "+9779812345679", ip: "203.0.113.2")
  end

  test "stops at the daily budget for the whole app and alerts admins once" do
    with_env("SMS_DAILY_LIMIT" => "1") do
      assert_nil deliver(phone: "+9779812345670")
      assert_enqueued_jobs 1, only: SmsBudgetAlertJob do
        assert_equal :global_limit, deliver(phone: "+9779812345671")
        assert_equal :global_limit, deliver(phone: "+9779812345672")
      end
    end
  end

  test "refuses banned numbers without sending anything" do
    BannedPhone.ban(PHONE, reason: "scam")
    assert_equal :banned, deliver
    assert_empty Sms::TestDelivery.deliveries
  end

  private
    def with_env(values)
      old = values.keys.index_with { |key| ENV[key] }
      values.each { |key, value| ENV[key] = value }
      yield
    ensure
      old.each { |key, value| ENV[key] = value }
    end
end
