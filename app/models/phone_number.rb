# frozen_string_literal: true

# Nepali mobile numbers are the only way to sign in. This turns whatever the user
# typed ("9812345678", "+977 981-234-5678", "९८१२३४५६७८") into one canonical
# form, "+9779812345678", or nil when it is not a Nepali mobile number.
module PhoneNumber
  # Nepal Telecom (984-986, 974-976), Ncell (980-982, 970-972) and Smart (961-962, 988).
  MOBILE = /\A9[678]\d{8}\z/

  module_function

  def normalize(input)
    digits = input.to_s.tr("०-९", "0-9").gsub(/\D/, "")
    digits = digits.delete_prefix("977") if digits.length == 13
    digits = digits.delete_prefix("0") if digits.length == 11
    "+977#{digits}" if MOBILE.match?(digits)
  end

  # The 10-digit local form, as SMS gateways and tel: links in Nepal expect it.
  def local(phone)
    phone.to_s.delete_prefix("+977")
  end

  # "98XXXXX678": enough for a user to recognise their own number in a log or a
  # screen, without exposing it.
  def mask(phone)
    digits = local(phone)
    "#{digits[0, 2]}XXXXX#{digits[-3, 3]}"
  end
end
