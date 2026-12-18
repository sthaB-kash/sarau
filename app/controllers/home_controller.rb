# frozen_string_literal: true

# The landing page: where renters start a search.
class HomeController < ApplicationController
  def show
    @areas = Area.ordered
  end
end
