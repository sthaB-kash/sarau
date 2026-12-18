# frozen_string_literal: true

require "active_storage/service/disk_service"

module ActiveStorage
  # Development and test stand-in for the public photo bucket. Rails' Disk
  # service spreads files into hashed folders; this one keeps the key as the
  # path (public/photos/listings/<uuid>/400.webp), so local photo URLs look
  # exactly like CDN URLs and are served as plain static files.
  class Service::FlatDiskService < Service::DiskService
    def path_for(key)
      File.join(root, key).tap do |path|
        raise ActiveStorage::InvalidKeyError unless File.expand_path(path).start_with?(File.expand_path(root))
      end
    end
  end
end
