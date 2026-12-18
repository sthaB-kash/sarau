# frozen_string_literal: true

# A one-time SMS sign-in code. Only HMAC digests of the phone and the code are
# stored; a code lives 5 minutes and allows 5 guesses. Sending is limited per
# phone, per IP and for the whole app, because every SMS costs money.
class PhoneVerification < ApplicationRecord
  CODE_TTL = 5.minutes
  MAX_ATTEMPTS = 5
  RESEND_AFTER = 60.seconds

  # Many Nepali users share one IP address (mobile carriers use CGNAT), so the IP
  # limit is generous; the per-phone limit does the real work.
  PHONE_DAILY_LIMIT = 5
  IP_DAILY_LIMIT = 100

  scope :for_phone, ->(phone) { where(phone_digest: digest_phone(phone)) }
  scope :usable, -> { where(consumed_at: nil).where(expires_at: Time.current..).where(attempts: ...MAX_ATTEMPTS) }

  # Creates a code for +phone+ and queues the SMS. Returns nil on success or a
  # symbol naming the limit that stopped it.
  def self.deliver(phone:, ip:)
    error = delivery_error(phone, ip)
    return error if error

    code = format("%06d", SecureRandom.random_number(1_000_000))
    create!(phone_digest: digest_phone(phone), code_digest: digest_code(phone, code), expires_at: CODE_TTL.from_now)
    SmsJob.deliver_later(to: phone, body: I18n.t("sms.sign_in_code", code:, minutes: CODE_TTL.in_minutes.to_i))
    nil
  end

  # Checks +code+ against the newest usable code for +phone+. Every guess counts
  # against MAX_ATTEMPTS, and the counter is updated atomically so parallel
  # guesses cannot get extra tries.
  def self.confirm(phone:, code:)
    verification = for_phone(phone).usable.order(created_at: :desc).first
    return false unless verification

    tried = where(id: verification.id).usable.update_all("attempts = attempts + 1")
    return false if tried.zero?
    return false unless ActiveSupport::SecurityUtils.secure_compare(verification.code_digest, digest_code(phone, code.to_s.tr("०-९", "0-9").strip))

    where(id: verification.id, consumed_at: nil).update_all(consumed_at: Time.current) == 1
  end

  def self.delivery_error(phone, ip)
    return :banned if BannedPhone.banned?(phone)
    return :too_soon if for_phone(phone).where(created_at: RESEND_AFTER.ago..).exists?
    return :phone_limit unless UsageCounter.consume("sms_phone", phone, limit: PHONE_DAILY_LIMIT)
    return :ip_limit unless UsageCounter.consume("sms_ip", ip, limit: IP_DAILY_LIMIT)
    return :global_limit unless consume_global_budget

    nil
  end

  # The whole app has a daily SMS budget, so an attacker cannot run up a bill.
  # Admins are alerted once, the first time it runs out each day.
  def self.consume_global_budget
    return true if UsageCounter.consume("sms_global", "all", limit: daily_budget)

    SmsBudgetAlertJob.perform_later if UsageCounter.consume("sms_alert", "all", limit: 1)
    false
  end

  def self.daily_budget
    Integer(ENV.fetch("SMS_DAILY_LIMIT", 1000))
  end

  def self.digest_phone(phone)
    KeyedDigest.hexdigest("phone", phone)
  end

  def self.digest_code(phone, code)
    KeyedDigest.hexdigest("sms code", "#{phone}:#{code}")
  end

  private_class_method :delivery_error, :consume_global_budget
end
