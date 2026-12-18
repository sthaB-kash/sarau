# frozen_string_literal: true

# Deletes photos uploaded more than a day ago that never became part of a
# listing (the owner gave up on the form), with their files.
class UnattachedPhotosCleanupJob < ApplicationJob
  queue_as :default

  def perform
    Photo.stale.includes(original_attachment: :blob).find_each(&:destroy!)
  end
end
