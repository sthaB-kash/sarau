# frozen_string_literal: true

class Admin::AdminActionPolicy < Admin::BasePolicy
  def index? = admin?
  def show? = admin?

  class Scope < Admin::BasePolicy::Scope
    def resolve
      user&.admin? ? scope.all : scope.none
    end
  end
end
