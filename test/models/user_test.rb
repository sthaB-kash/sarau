require "test_helper"

class UserTest < ActiveSupport::TestCase
  test "normalizes the phone number" do
    assert_equal "+9779812345678", User.create!(phone: "981-234-5678").phone
  end

  test "rejects numbers that are not Nepali mobiles" do
    assert_not User.new(phone: "014412345").valid?
  end

  test "promotes numbers in ADMIN_PHONES to admin and records it" do
    ENV["ADMIN_PHONES"] = "9812345678, 9800000009"
    user = nil
    assert_difference -> { AdminAction.count } do
      user = User.sign_in_with("+9779812345678")
    end
    assert user.admin?
    assert_equal "system", AdminAction.last.actor_label
  ensure
    ENV.delete("ADMIN_PHONES")
  end

  test "does not promote anyone else" do
    assert User.sign_in_with("+9779812345678").user?
  end

  test "staff are moderators and admins" do
    assert users(:moderator).staff?
    assert users(:admin).staff?
    assert_not users(:renter).staff?
  end
end
