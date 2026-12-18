# frozen_string_literal: true

# One listing photo. The phone uploads the original straight to the private
# bucket; PhotoProcessingJob turns it into WebP sizes in the public bucket and
# deletes the original. Photos not attached to a listing within a day are removed.
class Photo < ApplicationRecord
  WIDTHS = [ 400, 900, 1600 ].freeze

  belongs_to :user
  belongs_to :listing, optional: true, inverse_of: :photos
  has_one_attached :original, service: :originals

  enum :status, { pending: "pending", processing: "processing", ready: "ready", failed: "failed" },
       default: "pending", validate: true

  before_validation -> { self.storage_key ||= "listings/#{SecureRandom.uuid}" }, on: :create
end
