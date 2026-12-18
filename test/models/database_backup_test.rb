require "test_helper"

# Runs the real pg_dump and pg_restore against the test database.
class DatabaseBackupTest < ActiveSupport::TestCase
  setup { FileUtils.rm_rf(Rails.root.join("tmp/storage/backups")) }

  test "a backup can be restored, and the restored copy has the data" do
    key = DatabaseBackup.create(date: Date.new(2026, 12, 18))
    assert DatabaseBackup.service.exist?(key)
    assert_equal key, DatabaseBackup.latest_key(today: Date.new(2026, 12, 20))

    counts = DatabaseBackup.restore_check(key)
    assert_equal Listing.count, counts[:listings]
    assert_equal User.count, counts[:users]
    assert_predicate counts[:public_listings], :positive?
    assert_not database_exists?("#{DatabaseBackup.database}_restore_check"), "the scratch database is dropped"
  end

  test "keeps 14 days of backups" do
    old = DatabaseBackup.key_for(Date.new(2026, 12, 4))
    DatabaseBackup.service.upload(old, StringIO.new("old dump"))

    DatabaseBackup.create(date: Date.new(2026, 12, 18))
    assert_not DatabaseBackup.service.exist?(old)
  end

  test "the restore check fails loudly when there is no backup" do
    error = assert_raises(DatabaseBackup::Error) { DatabaseBackup.restore_check(nil) }
    assert_match "No backup found", error.message
  end

  test "a damaged dump fails the restore check and leaves no scratch database" do
    key = DatabaseBackup.key_for(Date.new(2026, 12, 18))
    DatabaseBackup.service.upload(key, StringIO.new("not a dump"))
    assert_raises(DatabaseBackup::Error) { DatabaseBackup.restore_check(key) }
    assert_not database_exists?("#{DatabaseBackup.database}_restore_check")
  end

  private
    def database_exists?(name)
      ActiveRecord::Base.connection.select_value("SELECT 1 FROM pg_database WHERE datname = #{ActiveRecord::Base.connection.quote(name)}").present?
    end
end
