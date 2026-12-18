# frozen_string_literal: true

# Settings for the Leaflet map controller. The tile provider comes from
# config.x.map_tile_url and config.x.map_tile_attribution (see
# config/application.rb); the Content Security Policy allows the same host.
module MapsHelper
  # Data attributes for a map element, so every map uses the same tiles and
  # stylesheet and callers only pass what differs (markers, centre, zoom).
  def map_data(**values)
    {
      controller: "map",
      map_tile_url_value: Rails.configuration.x.map_tile_url,
      map_attribution_value: Rails.configuration.x.map_tile_attribution,
      map_stylesheet_value: asset_path("leaflet.css")
    }.merge(values.transform_keys { |key| :"map_#{key}_value" })
  end
end
