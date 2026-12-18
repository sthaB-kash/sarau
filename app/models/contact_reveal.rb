# frozen_string_literal: true

# Records that a signed-in user saw an owner's phone number and exact pin. The
# daily limit stops one account from harvesting owners' numbers.
class ContactReveal < ApplicationRecord
  DAILY_LIMIT = 30

  belongs_to :user
  belongs_to :listing

  scope :today, -> { where(created_at: Time.current.all_day) }

  # Returns the reveal, or nil when the user has reached today's limit. Seeing
  # the same listing again on the same day does not count twice.
  def self.reveal(user:, listing:)
    existing = today.find_by(user:, listing:)
    return existing if existing
    return unless UsageCounter.consume("contact_reveal", "user:#{user.id}", limit: DAILY_LIMIT)

    create!(user:, listing:)
  end
end
