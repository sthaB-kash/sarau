# frozen_string_literal: true

# Tests only: keeps messages in memory so tests can read the code.
module Sms::TestDelivery
  Message = Data.define(:to, :body)

  module_function

  def deliver(to:, body:)
    deliveries << Message.new(to:, body:)
  end

  def deliveries
    @deliveries ||= []
  end
end
