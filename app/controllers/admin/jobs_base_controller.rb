# frozen_string_literal: true

# Mission Control Jobs inherits from this, so only admins see failed jobs.
class Admin::JobsBaseController < ActionController::Base
  include StaffOnly

  before_action :require_admin
end
