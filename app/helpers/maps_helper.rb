# frozen_string_literal: true

# Settings for the Leaflet map controller. The tile provider is configured by
# MAP_TILE_URL and MAP_TILE_ATTRIBUTION. The public OpenStreetMap tile server is
# the default for development only; its usage policy does not allow our traffic.
module MapsHelper
  OSM_TILES = "https://tile.openstreetmap.org/{z}/{x}/{y}.png"
  OSM_ATTRIBUTION = '&copy; <a href="https://www.openstreetmap.org/copyright">OpenStreetMap</a>'

  def map_data(**values)
    {
      controller: "map",
      map_tile_url_value: ENV.fetch("MAP_TILE_URL", OSM_TILES),
      map_attribution_value: ENV.fetch("MAP_TILE_ATTRIBUTION", OSM_ATTRIBUTION),
      map_stylesheet_value: asset_path("leaflet.css")
    }.merge(values.transform_keys { |key| :"map_#{key}_value" })
  end
end
