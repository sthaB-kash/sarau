# frozen_string_literal: true

# Weekly proof that the latest backup restores. A backup nobody has restored
# is only a hope; this fails loudly in Mission Control when it does not.
class DatabaseRestoreCheckJob < ApplicationJob
  queue_as :default

  def perform
    counts = DatabaseBackup.restore_check
    Rails.logger.info("Restore check passed: #{counts}")
  end
end
