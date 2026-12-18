# frozen_string_literal: true

require "vips"

# Turns an uploaded original into the files the app serves, then deletes it:
#
# - checks the real file type and size, not what the phone claimed
# - removes EXIF and GPS data (nothing is copied from the original's metadata)
# - writes WebP at 400, 900 and 1600 px wide (1600 is the permanent master copy),
#   a 1200x630 JPEG for link previews, and a tiny blurred placeholder
#
# Runs on its own "photos" queue with at most 2 at a time, so uploads never slow
# down searches or delay SMS codes.
class PhotoProcessingJob < ApplicationJob
  class InvalidPhoto < StandardError; end

  ACCEPTED_LOADERS = %w[jpegload jpegload_source pngload pngload_source webpload webpload_source heifload heifload_source].freeze
  MAX_PIXELS = 50_000_000 # Refuse decompression bombs.
  WEBP_QUALITY = 78

  queue_as :photos
  limits_concurrency to: 2, key: "photo-processing", duration: 5.minutes

  retry_on ActiveStorage::FileNotFoundError, wait: 10.seconds, attempts: 3
  discard_on ActiveJob::DeserializationError

  # Keep memory predictable on a small server: no operation cache, one vips
  # worker thread per job.
  Vips.cache_set_max(0)
  Vips.concurrency_set(1)

  def perform(photo)
    return unless photo.pending? || photo.processing?

    photo.processing!
    photo.original.blob.open { |file| process(photo, file.path) }
    photo.original.purge
  rescue InvalidPhoto, Vips::Error => error
    Rails.logger.warn("Photo #{photo.id} rejected: #{error.class}: #{error.message.first(200)}")
    photo.failed!
    photo.original.purge if photo.original.attached?
  end

  private
    def process(photo, path)
      verify!(path)

      master = nil
      Photo::WIDTHS.each do |width|
        image = Vips::Image.thumbnail(path, width, height: 10_000, size: :down)
        master = image if width == Photo::WIDTHS.last
        PhotoStorage.upload(photo.file_key("#{width}.webp"), image.webpsave_buffer(Q: WEBP_QUALITY, keep: :none),
                            content_type: "image/webp")
      end

      preview = Vips::Image.thumbnail(path, 1200, height: 630, crop: :attention)
      PhotoStorage.upload(photo.file_key("og.jpg"), preview.jpegsave_buffer(Q: 80, keep: :none, interlace: true),
                          content_type: "image/jpeg")

      photo.update!(status: :ready, width: master.width, height: master.height, placeholder: placeholder(path))
    end

    def verify!(path)
      raise InvalidPhoto, "file is larger than #{Photo::MAX_BYTES} bytes" if File.size(path) > Photo::MAX_BYTES

      image = Vips::Image.new_from_file(path, fail: true)
      raise InvalidPhoto, "not an accepted image type" unless ACCEPTED_LOADERS.include?(image.get("vips-loader"))
      raise InvalidPhoto, "image is too large" if image.width * image.height > MAX_PIXELS
    end

    # About 300 bytes, inlined in the page so something shows before the photo loads.
    def placeholder(path)
      tiny = Vips::Image.thumbnail(path, 24, height: 24, size: :down).gaussblur(1)
      "data:image/webp;base64,#{Base64.strict_encode64(tiny.webpsave_buffer(Q: 40, keep: :none))}"
    end
end
