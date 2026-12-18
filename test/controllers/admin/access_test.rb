require "test_helper"

class Admin::AccessTest < ActionDispatch::IntegrationTest
  ADMIN_ONLY = %w[/admin /admin/users /admin/admin_actions /admin/jobs].freeze
  STAFF = %w[/admin/moderation /admin/listings /admin/reports].freeze

  test "visitors are asked to sign in" do
    get "/admin/moderation"
    assert_redirected_to new_verification_path(locale: "en")
  end

  test "ordinary users get a 404 everywhere in /admin" do
    sign_in_as(users(:renter))
    (ADMIN_ONLY + STAFF).each do |path|
      get path
      assert_response :not_found, path
    end
  end

  test "moderators see listings and reports, but not users, the audit log, stats or jobs" do
    sign_in_as(users(:moderator))
    STAFF.each do |path|
      get path
      assert_response :success, path
    end
    ADMIN_ONLY.each do |path|
      get path
      assert_response :not_found, path
    end
  end

  # /admin/jobs needs the Solid Queue adapter, which tests do not use; that
  # admins can open it is checked on the development server.
  test "admins see everything, never cached" do
    sign_in_as(users(:admin))
    (ADMIN_ONLY + STAFF - %w[/admin/jobs]).each do |path|
      get path
      assert_response :success, path
      assert_equal "private, no-store", response.headers["Cache-Control"], path
    end
  end

  test "staff must sign in again after 12 hours" do
    sign_in_as(users(:admin))
    travel 13.hours do
      get "/admin/moderation"
      assert_redirected_to new_verification_path(locale: "en")
    end
  end

  test "a user promoted while signed in must sign in again to reach /admin" do
    sign_in_as(users(:renter))
    users(:renter).update_columns(role: "moderator")
    Session.where(user: users(:renter)).update_all(created_at: 13.hours.ago)
    get "/admin/moderation"
    assert_redirected_to new_verification_path(locale: "en")
  end

  test "listings in admin are read-only" do
    sign_in_as(users(:admin))
    get "/admin/listings/#{listings(:baneshwor_room).id}/edit"
    assert_response :not_found
  end
end
