# frozen_string_literal: true

class Admin::ReportPolicy < Admin::BasePolicy
  def index? = moderator_or_admin?
  def show? = moderator_or_admin?
end
