# frozen_string_literal: true

require "net/http"

# Sends SMS through Sparrow SMS (https://sparrowsms.com), a Nepali gateway.
# Needs SPARROW_SMS_TOKEN and SPARROW_SMS_FROM (the sender identity Sparrow gives you).
class Sms::SparrowDelivery
  ENDPOINT = URI("https://api.sparrowsms.com/v2/sms/")

  class Error < StandardError; end

  def deliver(to:, body:)
    response = Net::HTTP.post_form(ENDPOINT, token: ENV.fetch("SPARROW_SMS_TOKEN"), from: ENV.fetch("SPARROW_SMS_FROM"),
                                             to: PhoneNumber.local(to), text: body)
    return if response.is_a?(Net::HTTPSuccess)

    # Never include the body: it may contain a sign-in code.
    raise Error, "Sparrow SMS returned HTTP #{response.code} for #{PhoneNumber.mask(to)}"
  end
end
