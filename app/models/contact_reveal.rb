# frozen_string_literal: true

# Records that a signed-in user saw an owner's phone number and exact pin. Used
# for the daily reveal limit and the admin dashboard.
class ContactReveal < ApplicationRecord
  belongs_to :user
  belongs_to :listing
end
