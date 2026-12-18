# frozen_string_literal: true

# A listing a renter has saved to look at later.
class Favorite < ApplicationRecord
  belongs_to :user
  belongs_to :listing

  validates :listing_id, uniqueness: { scope: :user_id }
end
