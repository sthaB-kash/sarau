# frozen_string_literal: true

# Lookups for the landing page, kept out of the template so they can be tested.
module HomeHelper
  KIND_ICONS = { "room" => :bed, "flat" => :home, "apartment" => :building, "house" => :home,
                 "building" => :building, "shop" => :store, "land" => :mountain }.freeze
  # Kinds that are mostly sold, so their tile opens a "buy" search.
  SALE_KINDS = %w[building land].freeze
  TRUST_POINTS = { direct: :phone, free: :wallet, verified: :shield }.freeze
  HOW_STEPS = { search: :search, visit: :map, call: :phone }.freeze
  OWNER_POINTS = %i[free photos calls].freeze

  # Gives each property type tile a recognisable picture; unknown kinds fall back to a house.
  def kind_icon(kind)
    KIND_ICONS.fetch(kind, :home)
  end

  # Land and buildings are mostly sold, so their tile skips straight to a "buy" search.
  def kind_search_path(kind)
    search_path(purpose: SALE_KINDS.include?(kind) ? "sale" : "rent", kinds: [ kind ])
  end
end
