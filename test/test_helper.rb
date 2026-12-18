ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    setup do
      Rails.cache.clear
      Sms::TestDelivery.deliveries.clear
    end

    # A point in the Kathmandu Valley, for building listings in tests.
    def valley_point(lat: 27.6915, lng: 85.3420)
      Geo.point(lat:, lng:)
    end
  end
end

module ActionDispatch
  class IntegrationTest
    include ActiveJob::TestHelper

    # A recent Android Chrome, so allow_browser lets requests through.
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
      assert_redirected_to(/#{locale}/)
      user
    end

    def last_sms_code
      Sms::TestDelivery.deliveries.last&.body.to_s[/\d{6}/]
    end
  end
end
