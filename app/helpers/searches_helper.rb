# frozen_string_literal: true

module SearchesHelper
  # "Rooms for rent within 5 km of you" style heading, built from the search.
  def search_heading(search)
    what = search.kinds.one? ? t("listings.kinds_plural.#{search.kinds.first}") : t("searches.heading.places")
    purpose = t("searches.heading.#{search.purpose}")
    where = if search.area_record
      t("searches.heading.in_area", distance: local_number(search.effective_radius_km), area: search.area_record.name)
    elsif search.origin?
      t("searches.heading.near_you", distance: local_number(search.effective_radius_km))
    else
      t("searches.heading.valley")
    end
    t("searches.heading.format", what:, purpose:, where:)
  end
end
