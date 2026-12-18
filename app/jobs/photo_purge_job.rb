# frozen_string_literal: true

# Deletes a photo's resized files from the public bucket after the photo is
# deleted (with its listing, its owner's account, or by the cleanup job).
class PhotoPurgeJob < ApplicationJob
  queue_as :default

  def perform(storage_key)
    PhotoStorage.delete_prefixed(storage_key)
  end
end
