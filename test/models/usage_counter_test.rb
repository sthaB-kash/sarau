require "test_helper"

class UsageCounterTest < ActiveSupport::TestCase
  test "allows up to the limit and then refuses" do
    3.times { assert UsageCounter.consume("sms_phone", "+9779812345678", limit: 3) }
    assert_not UsageCounter.consume("sms_phone", "+9779812345678", limit: 3)
    assert_equal 3, UsageCounter.today("sms_phone", "+9779812345678")
  end

  test "counts each key and each day separately" do
    assert UsageCounter.consume("sms_phone", "a", limit: 1)
    assert UsageCounter.consume("sms_phone", "b", limit: 1)
    assert UsageCounter.consume("sms_ip", "a", limit: 1)

    travel 1.day do
      assert UsageCounter.consume("sms_phone", "a", limit: 1)
    end
  end

  test "is not reset by clearing the cache" do
    assert UsageCounter.consume("contact_reveal", "user-1", limit: 1)
    Rails.cache.clear
    assert_not UsageCounter.consume("contact_reveal", "user-1", limit: 1)
  end

  test "stores keys as digests, never in plain text" do
    UsageCounter.consume("sms_ip", "203.0.113.9", limit: 5)
    assert_not UsageCounter.exists?(key_digest: "203.0.113.9")
  end

  test "rejects unknown scopes" do
    assert_raises(ArgumentError) { UsageCounter.consume("nope", "a", limit: 1) }
  end
end
