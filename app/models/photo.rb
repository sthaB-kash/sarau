# frozen_string_literal: true

# One listing photo. The phone uploads the original straight to the private
# bucket; PhotoProcessingJob turns it into WebP sizes in the public bucket and
# deletes the original. Photos not attached to a listing within a day are removed.
class Photo < ApplicationRecord
  WIDTHS = [ 400, 900, 1600 ].freeze
  MAX_BYTES = 12.megabytes
  CONTENT_TYPES = %w[image/jpeg image/png image/webp image/heic image/heif].freeze
  # Photos a user may have uploaded but not yet attached to a listing, so the
  # upload endpoint cannot be used as free storage.
  MAX_UNATTACHED_PER_USER = 60
  UNATTACHED_LIFETIME = 24.hours

  belongs_to :user
  belongs_to :listing, optional: true, inverse_of: :photos
  has_one_attached :original, service: :originals

  enum :status, { pending: "pending", processing: "processing", ready: "ready", failed: "failed" },
       default: "pending", validate: true

  scope :unattached, -> { where(listing_id: nil) }
  scope :stale, -> { unattached.where(created_at: ...UNATTACHED_LIFETIME.ago) }

  before_validation -> { self.storage_key ||= "listings/#{SecureRandom.uuid}" }, on: :create
  after_destroy_commit -> { PhotoPurgeJob.perform_later(storage_key) }

  # Creates a photo with an empty original the phone can upload straight to
  # storage. Returns the photo; the signed upload URL comes from the blob.
  def self.prepare_upload(user:, filename:, byte_size:, checksum:, content_type:)
    # The file does not exist yet, and PhotoProcessingJob checks the real type, so
    # Active Storage must not try to identify or analyze it.
    blob = ActiveStorage::Blob.create_before_direct_upload!(filename:, byte_size:, checksum:, content_type:,
                                                             metadata: { identified: true, analyzed: true },
                                                             service_name: :originals)
    user.photos.create!(original: blob)
  end

  # Called when the phone says its upload finished. Queues processing only if
  # the file is really there.
  def uploaded
    return false unless pending? && original.attached? && original.blob.service.exist?(original.blob.key)

    PhotoProcessingJob.perform_later(self)
    true
  end

  def url(width = 900)
    PhotoStorage.url(file_key("#{width}.webp"))
  end

  def og_image_url
    PhotoStorage.url(file_key("og.jpg"))
  end

  def srcset
    WIDTHS.map { |width| "#{url(width)} #{width}w" }.join(", ")
  end

  def file_key(name)
    "#{storage_key}/#{name}"
  end
end
