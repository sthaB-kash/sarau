# frozen_string_literal: true

# Admin policies. Admins may do everything; moderators work on listings and
# reports only.
class Admin::BasePolicy < ApplicationPolicy
  private
    def admin? = user&.admin?
    def moderator_or_admin? = user&.staff?

  class Scope < ApplicationPolicy::Scope
    def resolve
      user&.staff? ? scope.all : scope.none
    end
  end
end
