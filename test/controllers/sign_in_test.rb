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
    assert_equal "1", cookies[:signed_in]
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
    assert_predicate cookies[:signed_in], :blank?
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

  test "the sign-in hint cookie is readable by the header script and holds no secret" do
    sign_in_as(users(:renter))
    hint = Array(response.headers["Set-Cookie"]).flat_map { |header| header.split("\n") }
                                                .find { |line| line.start_with?("signed_in=") }
    assert_match(/\Asigned_in=1;/, hint)
    assert_no_match(/httponly/i, hint)
  end

  test "the header offers sign in, the account and posting a listing" do
    get home_path(locale: "en")
    assert_select "header a[href=?][data-auth-nav-target=signedOut]", new_verification_path(locale: "en")
    assert_select "header a[href=?][data-auth-nav-target=signedIn][hidden]", account_path(locale: "en")
    assert_select "header a[href=?]", new_listing_path(locale: "en"), text: /Post a listing/
  end
end
