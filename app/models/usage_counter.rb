# frozen_string_literal: true

# Daily counters for limits that cost money or protect owners: SMS codes sent per
# phone, per IP and for the whole app, and contact reveals per user. They live in
# PostgreSQL, not the cache, so clearing the cache never resets a limit, and each
# increment is a single atomic upsert, so concurrent requests cannot overshoot.
class UsageCounter < ApplicationRecord
  SCOPES = %w[sms_phone sms_ip sms_global sms_alert contact_reveal].freeze

  validates :scope, inclusion: { in: SCOPES }

  # Adds one to today's count if it is still below +limit+. Returns true when the
  # caller may go ahead, false when the limit has been reached.
  def self.consume(scope, key, limit:)
    raise ArgumentError, "unknown scope #{scope}" unless SCOPES.include?(scope)
    return false if limit < 1

    sql = sanitize_sql_array([ <<~SQL, scope, KeyedDigest.hexdigest("usage counter", key), Date.current ])
      INSERT INTO usage_counters (scope, key_digest, day, count)
      VALUES (?, ?, ?, 1)
      ON CONFLICT (scope, key_digest, day)
      DO UPDATE SET count = usage_counters.count + 1
      WHERE usage_counters.count < #{Integer(limit)}
      RETURNING count
    SQL
    # uncached: the query cache would otherwise replay the first result of this
    # identical-looking statement instead of running it again.
    uncached { connection.select_value(sql) }.present?
  end

  # Today's count, for dashboards and messages.
  def self.today(scope, key)
    find_by(scope:, key_digest: KeyedDigest.hexdigest("usage counter", key), day: Date.current)&.count.to_i
  end
end
