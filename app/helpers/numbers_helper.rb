# frozen_string_literal: true

# Numbers the way people in Nepal read them: lakh grouping (12,50,000) in both
# languages, and Devanagari digits on Nepali pages.
module NumbersHelper
  DEVANAGARI_DIGITS = "०१२३४५६७८९"

  # "रु १२,५००" or "Rs 12,500".
  def npr(amount)
    "#{t('money.currency')} #{local_number(amount)}"
  end

  # Price with its period for rentals: "रु १२,५०० /महिना".
  def listing_price(listing)
    price = npr(listing.price_npr)
    listing.purpose == "rent" ? "#{price} #{t('money.per_month')}" : price
  end

  def local_number(number)
    integer, fraction = number.to_s.split(".")
    grouped = lakh_group(integer)
    grouped = "#{grouped}.#{fraction}" if fraction.present? && fraction.to_i.positive?
    I18n.locale == :ne ? grouped.tr("0-9", DEVANAGARI_DIGITS) : grouped
  end

  # "2.4 km" / "२.४ कि.मि." or "350 m" / "३५० मि.".
  def distance(metres)
    return if metres.nil?

    if metres < 1000
      t("units.metres", count: local_number((metres / 10.0).round * 10))
    else
      t("units.kilometres", count: local_number((metres / 1000.0).round(1)))
    end
  end

  private
    def lakh_group(digits)
      sign = digits.start_with?("-") ? "-" : ""
      digits = digits.delete_prefix("-")
      return sign + digits if digits.length <= 3

      head = digits[0...-3].reverse.scan(/\d{1,2}/).join(",").reverse
      "#{sign}#{head},#{digits[-3..]}"
    end
end
