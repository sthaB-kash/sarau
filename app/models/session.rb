# frozen_string_literal: true

# A signed-in device. The cookie holds a random token; only its SHA-256 digest is
# stored here, so a database leak does not let anyone sign in. Staff sessions are
# short because they can hide listings and ban people.
class Session < ApplicationRecord
  USER_LIFETIME = 60.days
  STAFF_LIFETIME = 12.hours

  belongs_to :user

  scope :active, -> { where(expires_at: Time.current..) }

  # Starts a session for +user+ and returns it with the raw token for the cookie.
  def self.start(user, ip_address:, user_agent:)
    token = SecureRandom.base58(32)
    lifetime = user.staff? ? STAFF_LIFETIME : USER_LIFETIME
    session = user.sessions.create!(token_digest: digest(token), expires_at: lifetime.from_now,
                                    ip_address:, user_agent: user_agent.to_s.first(255))
    [ session, token ]
  end

  def self.find_by_token(token)
    return if token.blank?

    active.includes(:user).find_by(token_digest: digest(token))
  end

  def self.digest(token)
    OpenSSL::Digest::SHA256.hexdigest(token)
  end
end
