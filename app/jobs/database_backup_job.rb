# frozen_string_literal: true

# Daily database backup to R2. A failure stays in Mission Control's failed
# jobs and is retried, so a missed night is visible to admins.
class DatabaseBackupJob < ApplicationJob
  queue_as :default

  retry_on DatabaseBackup::Error, wait: 15.minutes, attempts: 3

  def perform
    DatabaseBackup.create
  end
end
