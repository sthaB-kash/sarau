# frozen_string_literal: true

# Anyone can see a live listing. Only its owner can change it, and staff can see
# hidden or expired ones while moderating.
class ListingPolicy < ApplicationPolicy
  def show?
    record.visible_to_public? || owner? || staff?
  end

  def create?
    user.present? && !user.banned?
  end

  def update?
    owner? && !user.banned? && !record.hidden?
  end

  def destroy?
    owner?
  end
end
