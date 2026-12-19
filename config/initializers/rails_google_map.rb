# frozen_string_literal: true

# The map on a listing page is a Google Maps embed (rails_google_map). It shows
# only the listing's shifted public point, never the exact pin.
#
# Set GOOGLE_MAPS_EMBED_KEY in production: the Maps Embed API is free, but needs
# a key. Restrict the key to your domain in the Google Cloud console, because it
# reaches the browser in the iframe URL. Without a key (development) the gem
# falls back to Google's keyless embed, which works but is not an official API.
#
# The search map and the pin picker in the listing form stay on Leaflet: an
# embed iframe cannot show many markers or report where the owner tapped.
RailsGoogleMap.configure do |config|
  config.api_key = ENV["GOOGLE_MAPS_EMBED_KEY"].presence
  config.zoom = 16
  config.wrapper_class = "overflow-hidden rounded-2xl bg-muted-100"
  config.map_class = "block h-64 w-full border-0"
end
