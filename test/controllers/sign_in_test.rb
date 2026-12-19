require "test_helper"

class SignInTest < ActionDispatch::IntegrationTest
  test "signs in with a mobile number and an SMS code" do
    post verification_path(locale: "en"), params: { phone: "9812345678" }
    assert_redirected_to new_session_path(locale: "en")

    perform_enqueued_jobs(only: SmsJob)
    assert_equal "+9779812345678", Sms::TestDelivery.deliveries.last.to

    post session_path(locale: "en"), params: { code: last_sms_code }
    assert_redirected_to home_path(locale: "en")

    cookie = response.headers["Set-Cookie"].to_s
    assert_match(/sarau_session=/, cookie)
    assert_match(/httponly/i, cookie)
    assert_match(/samesite=lax/i, cookie)
    assert User.exists?(phone: "+9779812345678")
  end

  test "rejects a number that is not a Nepali mobile" do
    post verification_path(locale: "en"), params: { phone: "12345" }
    assert_response :unprocessable_entity
    assert_empty enqueued_jobs
  end

  test "rejects a wrong code" do
    post verification_path(locale: "en"), params: { phone: "9812345678" }
    post session_path(locale: "en"), params: { code: "000000" }
    assert_response :unprocessable_entity
    assert_nil Session.last
  end

  test "asks for the number first when there is no pending sign-in" do
    get new_session_path(locale: "ne")
    assert_redirected_to new_verification_path(locale: "ne")
  end

  test "does not sign in a banned user" do
    user = users(:banned)
    post verification_path(locale: "en"), params: { phone: PhoneNumber.local(user.phone) }
    perform_enqueued_jobs(only: SmsJob)
    post session_path(locale: "en"), params: { code: last_sms_code }
    assert_redirected_to new_verification_path(locale: "en")
    assert_empty user.sessions
  end

  test "signs out and removes the session" do
    sign_in_as(users(:renter))
    assert_difference -> { Session.count }, -1 do
      delete session_path(locale: "en")
    end
    assert_redirected_to home_path(locale: "en")
  end

  test "never writes the code to the log" do
    log = StringIO.new
    old_logger = Rails.logger
    Rails.logger = ActiveSupport::Logger.new(log)
    ActiveJob::Base.logger = Rails.logger
    post verification_path(locale: "en"), params: { phone: "9812345678" }
    perform_enqueued_jobs(only: SmsJob)
    assert_no_match(/#{last_sms_code}/, log.string)
  ensure
    Rails.logger = old_logger
    ActiveJob::Base.logger = old_logger
  end

end
