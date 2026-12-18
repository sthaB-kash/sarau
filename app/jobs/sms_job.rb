# frozen_string_literal: true

# Sends one SMS in the background on the fast "sms" queue, so a slow gateway
# never holds up a web request and photo processing never delays a code.
#
# The recipient and body are encrypted before they are queued: job arguments are
# stored in the queue database and shown in Mission Control, and a sign-in code
# must not be readable there or in the logs.
class SmsJob < ApplicationJob
  queue_as :sms
  self.log_arguments = false

  retry_on Sms::SparrowDelivery::Error, Net::OpenTimeout, Net::ReadTimeout, wait: 5.seconds, attempts: 3

  def self.deliver_later(to:, body:)
    perform_later(encryptor.encrypt_and_sign({ "to" => to, "body" => body }, expires_in: 10.minutes))
  end

  def self.encryptor
    key = Rails.application.key_generator.generate_key("sarau sms job", ActiveSupport::MessageEncryptor.key_len)
    ActiveSupport::MessageEncryptor.new(key)
  end

  def perform(payload)
    message = self.class.encryptor.decrypt_and_verify(payload)
    # An expired payload (a code older than its own lifetime) is simply dropped.
    return unless message

    Sms.deliver(to: message.fetch("to"), body: message.fetch("body"))
  end
end
