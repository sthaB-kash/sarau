# frozen_string_literal: true

# Sends "/" to /ne or /en. This is the one place a stored preference or the
# browser's language is used, and the redirect is never cached because it
# differs from visitor to visitor.
class LocaleRedirectsController < ApplicationController
  def show
    response.headers["Cache-Control"] = "private, no-store"
    redirect_to home_path(locale: preferred_locale)
  end

  private
    def preferred_locale
      stored = cookies[:locale].presence_in(%w[ne en])
      return stored if stored

      request.headers["Accept-Language"].to_s.downcase.start_with?("en") ? "en" : "ne"
    end
end
