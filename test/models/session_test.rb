require "test_helper"

class SessionTest < ActiveSupport::TestCase
  test "stores only a SHA-256 digest of the token" do
    session, token = Session.start(users(:renter), ip_address: "203.0.113.1", user_agent: "test")
    assert_equal OpenSSL::Digest::SHA256.hexdigest(token), session.token_digest
    assert_equal session, Session.find_by_token(token)
  end

  test "keeps normal users signed in for 60 days" do
    session, token = Session.start(users(:renter), ip_address: nil, user_agent: nil)
    assert_in_delta 60.days.from_now, session.expires_at, 5.seconds
    travel 61.days do
      assert_nil Session.find_by_token(token)
    end
  end

  test "ends staff sessions after 12 hours" do
    session, token = Session.start(users(:admin), ip_address: nil, user_agent: nil)
    assert_in_delta 12.hours.from_now, session.expires_at, 5.seconds
    travel 13.hours do
      assert_nil Session.find_by_token(token)
    end
  end

  test "finds nothing for a blank or unknown token" do
    assert_nil Session.find_by_token(nil)
    assert_nil Session.find_by_token("nope")
  end
end
