# frozen_string_literal: true

# Sends text messages through the delivery method set in
# config.x.sms_delivery: :console in development (prints to the terminal), :test
# in tests (keeps messages in memory) and :sparrow in production.
module Sms
  module_function

  def deliver(to:, body:)
    delivery.deliver(to:, body:)
  end

  def delivery
    case Rails.configuration.x.sms_delivery
    when :sparrow then SparrowDelivery.new
    when :test then TestDelivery
    when :console then ConsoleDelivery
    else raise ArgumentError, "Unknown SMS delivery #{Rails.configuration.x.sms_delivery.inspect}"
    end
  end
end
