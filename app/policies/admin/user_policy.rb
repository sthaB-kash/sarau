# frozen_string_literal: true

# Moderators reach users only to change their listing limit.
class Admin::UserPolicy < Admin::BasePolicy
  def index? = admin?
  def show? = admin?
  def edit? = admin?
  def update? = admin?
  def change_listing_limit? = moderator_or_admin?

  class Scope < Admin::BasePolicy::Scope
    def resolve
      user&.admin? ? scope.all : scope.none
    end
  end
end
