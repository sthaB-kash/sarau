json.data @result.listings do |listing|
  json.id listing.id
  json.kind listing.kind
  json.purpose listing.purpose
  json.poster_type listing.poster_type
  json.title listing.title
  json.price_npr listing.price_npr
  json.bedrooms listing.bedrooms
  json.size_aana listing.size_aana&.to_f
  json.amenities listing.amenities
  json.area do
    json.slug listing.area_slug
    json.name_en listing.area_name_en
    json.name_ne listing.area_name_ne
  end
  # The shifted public point, never the exact pin.
  json.location do
    json.lat listing.lat
    json.lng listing.lng
  end
  json.distance_m listing.distance_m
  json.published_at listing.published_at.utc.iso8601
  json.expires_at listing.expires_at.utc.iso8601
  json.photo(listing.cover_storage_key && {
    placeholder: listing.cover_placeholder,
    urls: Photo::WIDTHS.to_h { |width| [ width.to_s, listing.cover_url(width) ] }
  })
  json.urls do
    json.ne listing_url(listing.id, locale: "ne")
    json.en listing_url(listing.id, locale: "en")
  end
end
json.next_cursor @result.next_cursor
json.meta do
  json.purpose @search.purpose
  json.sort @search.effective_sort
  json.radius_km @search.effective_radius_km
  json.origin(@search.origin? ? { lat: @search.lat, lng: @search.lng } : nil)
  json.count @result.listings.size
end
