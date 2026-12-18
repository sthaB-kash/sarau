# frozen_string_literal: true

# Remembers banned numbers by digest only, so a ban survives account deletion
# without keeping the phone number itself.
class BannedPhone < ApplicationRecord
  def self.banned?(phone)
    exists?(phone_digest: PhoneVerification.digest_phone(phone))
  end

  def self.ban(phone, reason:)
    find_or_create_by!(phone_digest: PhoneVerification.digest_phone(phone)) { |banned| banned.reason = reason }
  end

  def self.unban(phone)
    where(phone_digest: PhoneVerification.digest_phone(phone)).delete_all
  end
end
