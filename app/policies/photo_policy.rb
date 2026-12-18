# frozen_string_literal: true

# Only the person who uploaded a photo can see its status or remove it, and
# banned users cannot upload at all.
class PhotoPolicy < ApplicationPolicy
  def create?
    user.present? && !user.banned? && user.photos.unattached.count < Photo::MAX_UNATTACHED_PER_USER
  end

  def show? = owner?
  def update? = owner?
  def destroy? = owner?
end
