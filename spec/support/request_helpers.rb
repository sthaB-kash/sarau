# frozen_string_literal: true

# What request specs share with the Minitest integration tests: a phone browser
# (so allow_browser lets requests through) and sign-in through the real SMS flow.
module RequestHelpers
  # A recent Android Chrome.
  MOBILE_CHROME = "Mozilla/5.0 (Linux; Android 13; SM-A145F) AppleWebKit/537.36 (KHTML, like Gecko) " \
                  "Chrome/131.0.0.0 Mobile Safari/537.36"

  %i[get post patch put delete head].each do |verb|
    define_method(verb) do |path, **options|
      options[:headers] = { "User-Agent" => MOBILE_CHROME }.merge(options[:headers] || {})
      super(path, **options)
    end
  end

  # Signs in through the real SMS flow, reading the code from the test SMS box.
  def sign_in_as(user, locale: "en")
    post verification_path(locale:), params: { phone: PhoneNumber.local(user.phone) }
    perform_enqueued_jobs(only: SmsJob)
    post session_path(locale:), params: { code: last_sms_code }
    expect(response).to redirect_to(/#{locale}/)
    user
  end

  # The 6-digit code from the last SMS the app sent.
  def last_sms_code
    Sms::TestDelivery.deliveries.last&.body.to_s[/\d{6}/]
  end

  # The last response as a page Capybara matchers (have_css, have_link) can read.
  def html
    Capybara.string(response.body)
  end

  # Every Set-Cookie line of the last response, whether Rack gave an array or a string.
  def set_cookie_lines
    Array(response.headers["Set-Cookie"]).flat_map { |header| header.split("\n") }
  end
end

RSpec.configure do |config|
  config.include ActiveJob::TestHelper, type: :request
  config.include RequestHelpers, type: :request
end
