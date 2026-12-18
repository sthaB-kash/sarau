# frozen_string_literal: true

module ListingsHelper
  # Short prices for map markers: "12k" / "१२ हजार", "45 L" / "४५ लाख", "1.5 Cr" / "१.५ करोड".
  def short_price(amount)
    value, unit = if amount >= 10_000_000 then [ amount / 10_000_000.0, :crore ]
    elsif amount >= 100_000 then [ amount / 100_000.0, :lakh ]
    elsif amount >= 1_000 then [ amount / 1_000.0, :thousand ]
    else [ amount, nil ]
    end
    number = local_number(value.round(1).to_s.delete_suffix(".0"))
    unit ? t("money.short.#{unit}", number:) : number
  end

  # "Room · Baneshwor" style line under the price, without the middle dot.
  def listing_summary(listing)
    [ t("listings.kinds.#{listing.kind}"), listing.respond_to?(:area_name) ? listing.area_name : listing.area.name ].join(", ")
  end

  # Facts that matter for this kind of place: bedrooms for homes, size for land.
  def listing_facts(listing)
    facts = []
    facts << t("listings.facts.bedrooms", count: listing.bedrooms, number: local_number(listing.bedrooms)) if listing.bedrooms.to_i.positive?
    facts << t("listings.facts.size_aana", number: local_number(listing.size_aana.to_s.sub(/\.0+\z/, ""))) if listing.size_aana.present?
    facts
  end

  # Markers for the Leaflet map controller.
  def map_markers(listings)
    listings.map { |listing| { lat: listing.lat, lng: listing.lng, label: short_price(listing.price_npr), url: listing_path(listing.id) } }
  end

  def whatsapp_url(phone, text)
    "https://wa.me/#{phone.delete_prefix('+')}?text=#{ERB::Util.url_encode(text)}"
  end

  def tel_url(phone)
    "tel:#{phone}"
  end

  def exact_pin_url(listing)
    "https://www.openstreetmap.org/?mlat=#{listing.lat}&mlon=#{listing.lng}#map=18/#{listing.lat}/#{listing.lng}"
  end
end
