# frozen_string_literal: true

require "open3"

# Daily dumps of the main database to the private "backups" storage service
# (an R2 bucket in production), kept for 14 days, and a restore check that
# proves the latest dump can actually be restored.
#
# Only the primary database is backed up. The cache and queue databases hold
# nothing that cannot be rebuilt: cached pages and pending jobs.
#
# Dumps are named by date, so keeping 14 days and finding the latest need no
# bucket listing: Active Storage services can only check, read and delete keys.
class DatabaseBackup
  KEEP_DAYS = 14
  PREFIX = "postgres"

  class Error < StandardError; end

  # Dumps the database and uploads it, then deletes the dump that has just
  # fallen out of the retention window. Returns the new key.
  def self.create(date: Date.current)
    key = key_for(date)
    Tempfile.create([ "sarau", ".dump" ], binmode: true) do |file|
      run!("pg_dump", "--format=custom", "--no-owner", "--no-acl", "--file", file.path, database)
      service.upload(key, file, checksum: OpenSSL::Digest::MD5.file(file.path).base64digest)
    end
    service.delete(key_for(date - KEEP_DAYS))
    key
  end

  # The newest dump still kept, or nil when there is none.
  def self.latest_key(today: Date.current)
    (0...KEEP_DAYS).map { |days_ago| key_for(today - days_ago) }.find { |key| service.exist?(key) }
  end

  # Restores a dump into a scratch database, checks that the important
  # tables and the public view came back, and drops the scratch database.
  # Returns row counts; raises Error when the restore is not usable.
  def self.restore_check(key = latest_key)
    raise Error, "No backup found in the last #{KEEP_DAYS} days" unless key

    scratch = "#{database}_restore_check"
    Tempfile.create([ "sarau", ".dump" ], binmode: true) do |file|
      file.write(service.download(key))
      file.flush
      run!("dropdb", "--if-exists", scratch)
      run!("createdb", scratch)
      run!("pg_restore", "--no-owner", "--no-acl", "--exit-on-error", "--dbname", scratch, file.path)
      counts_in(scratch)
    ensure
      run!("dropdb", "--if-exists", scratch)
    end
  end

  def self.key_for(date) = "#{PREFIX}/#{database}-#{date.iso8601}.dump"

  # Storage is resolved on use so tests and the console see the configured service.
  def self.service
    ActiveStorage::Blob.services.fetch(:backups)
  end

  def self.database
    config.database
  end

  def self.config
    ActiveRecord::Base.connection_db_config
  end

  # Runs a PostgreSQL client tool with the app's connection settings in the
  # environment, so the password never appears in the process list.
  def self.run!(*command)
    _output, error, status = Open3.capture3(pg_env, *command)
    raise Error, "#{command.first} failed: #{error.strip}" unless status.success?
  end

  def self.pg_env
    settings = config.configuration_hash
    { "PGHOST" => settings[:host], "PGPORT" => settings[:port]&.to_s, "PGUSER" => settings[:username],
      "PGPASSWORD" => settings[:password] }.compact
  end

  # Counts from the restored copy. A restore that lost the schema or the data
  # fails here rather than on the day it is needed.
  def self.counts_in(scratch)
    expected = ActiveRecord::Base.connection.select_value("SELECT count(*) FROM listings").to_i
    sql = "SELECT (SELECT count(*) FROM listings), (SELECT count(*) FROM users), (SELECT count(*) FROM public_listings)"
    output, error, status = Open3.capture3(pg_env, "psql", "--no-psqlrc", "--tuples-only", "--no-align",
                                           "--field-separator=,", "--dbname", scratch, "--command", sql)
    raise Error, "Checking the restored database failed: #{error.strip}" unless status.success?

    listings, users, public_listings = output.strip.split(",").map(&:to_i)
    raise Error, "Restored copy has no listings, the live database has #{expected}" if listings.zero? && expected.positive?

    { listings:, users:, public_listings: }
  end

  private_class_method :run!, :pg_env, :counts_in, :config
end
