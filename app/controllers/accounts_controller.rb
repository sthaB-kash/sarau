# frozen_string_literal: true

# The signed-in user's own account: their name, and deleting everything.
class AccountsController < ApplicationController
  require_sign_in
  before_action :private_page

  def show
    @user = current_user
  end

  def update
    @user = current_user
    if @user.update(params.expect(user: [ :name ]))
      redirect_to account_path, notice: t(".updated")
    else
      render :show, status: :unprocessable_entity
    end
  end

  def destroy
    current_user.delete_account
    end_session
    redirect_to home_path, notice: t(".deleted"), status: :see_other
  end
end
