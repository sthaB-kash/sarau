# frozen_string_literal: true

# Development only: prints the message (and the sign-in code in it) to the
# terminal instead of sending it.
module Sms::ConsoleDelivery
  module_function

  def deliver(to:, body:)
    raise "Console SMS delivery must never run in production" if Rails.env.production?

    $stdout.puts "\n[SMS to #{to}] #{body}\n"
  end
end
