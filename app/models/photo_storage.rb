# frozen_string_literal: true

# The public photo bucket. Resized photos are written here by PhotoProcessingJob
# and served straight from the CDN (PHOTOS_PUBLIC_URL), never through Rails. In
# development the bucket is public/photos, served as static files at /photos.
module PhotoStorage
  module_function

  def service
    ActiveStorage::Blob.services.fetch(:photos_public)
  end

  def upload(key, data, content_type:)
    service.upload(key, StringIO.new(data), content_type:)
  end

  def exist?(key)
    service.exist?(key)
  end

  def delete_prefixed(prefix)
    service.delete_prefixed("#{prefix}/")
  end

  def url(key)
    "#{ENV.fetch('PHOTOS_PUBLIC_URL', '/photos').delete_suffix('/')}/#{key}"
  end
end
