# frozen_string_literal: true

require "openssl"

# HMAC-SHA256 digests keyed from secret_key_base. Used where we must look a value
# up later (phone numbers, SMS codes, IP addresses) but never want to store it in
# plain text. Each purpose gets its own derived key, so digests cannot be compared
# across tables.
module KeyedDigest
  module_function

  def hexdigest(purpose, value)
    OpenSSL::HMAC.hexdigest("SHA256", key_for(purpose), value.to_s)
  end

  def key_for(purpose)
    @keys ||= {}
    @keys[purpose] ||= Rails.application.key_generator.generate_key("sarau keyed digest: #{purpose}", 32)
  end
end
