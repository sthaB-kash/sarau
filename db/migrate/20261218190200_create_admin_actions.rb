# Append-only audit log of everything staff do: who, what, when and why. The actor
# is stored by id and label without a foreign key, so deleting an account never
# rewrites history, and a trigger refuses UPDATE and DELETE of rows from any client.
# (TRUNCATE stays possible for database maintenance and `db:seed:replant`.)
class CreateAdminActions < ActiveRecord::Migration[8.1]
  def up
    create_table :admin_actions do |t|
      t.bigint :actor_id
      t.string :actor_label, null: false
      t.string :action, null: false
      t.string :target_type
      t.bigint :target_id
      t.text :reason
      t.jsonb :metadata, null: false, default: {}
      t.datetime :created_at, null: false
      t.index :created_at
      t.index %i[target_type target_id]
    end

    execute <<~SQL
      CREATE FUNCTION admin_actions_append_only() RETURNS trigger
      LANGUAGE plpgsql AS $$
      BEGIN
        RAISE EXCEPTION 'admin_actions is append-only';
      END;
      $$;

      CREATE TRIGGER admin_actions_append_only
      BEFORE UPDATE OR DELETE ON admin_actions
      FOR EACH ROW EXECUTE FUNCTION admin_actions_append_only();
    SQL
  end

  def down
    drop_table :admin_actions
    execute "DROP FUNCTION admin_actions_append_only()"
  end
end
