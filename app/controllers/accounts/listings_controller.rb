# frozen_string_literal: true

# "My listings": everything the signed-in user has posted, newest first.
class Accounts::ListingsController < ApplicationController
  require_sign_in
  before_action :private_page

  def index
    @listings = current_user.listings.includes(:area, :photos).order(created_at: :desc)
  end
end
