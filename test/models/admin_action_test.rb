require "test_helper"

class AdminActionTest < ActiveSupport::TestCase
  test "records who did what to what and why" do
    action = AdminAction.record(actor: users(:admin), action: "ban_user", target: users(:broker), reason: "Scam")
    assert_equal users(:admin).id, action.actor_id
    assert_equal [ "User", users(:broker).id ], [ action.target_type, action.target_id ]
    assert_equal "Scam", action.reason
  end

  test "cannot be changed through the app" do
    action = AdminAction.record(actor: nil, action: "ban_user", reason: "x")
    assert_raises(ActiveRecord::ReadOnlyRecord) { action.update!(reason: "changed") }
    assert_raises(ActiveRecord::ReadOnlyRecord) { action.destroy }
  end

  test "cannot be changed in the database either" do
    action = AdminAction.record(actor: nil, action: "ban_user", reason: "x")
    assert_raises(ActiveRecord::StatementInvalid) { AdminAction.where(id: action.id).update_all(reason: "changed") }
  end

  test "cannot be deleted in the database" do
    AdminAction.record(actor: nil, action: "ban_user", reason: "x")
    assert_raises(ActiveRecord::StatementInvalid) { AdminAction.delete_all }
  end
end
