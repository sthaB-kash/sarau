# frozen_string_literal: true

# Default deny. Each policy opens up only what its record needs.
class ApplicationPolicy
  attr_reader :user, :record

  def initialize(user, record)
    @user = user
    @record = record
  end

  def index? = false
  def show? = false
  def create? = false
  def new? = create?
  def update? = false
  def edit? = update?
  def destroy? = false

  private
    def owner?
      user.present? && record.respond_to?(:user_id) && record.user_id == user.id
    end

    def staff?
      user&.staff?
    end

  # Scopes start empty; subclasses widen them.
  class Scope
    def initialize(user, scope)
      @user = user
      @scope = scope
    end

    def resolve
      scope.none
    end

    private
      attr_reader :user, :scope
  end
end
