# frozen_string_literal: true

# Every public URL carries its language (/ne/..., /en/...). The language comes only
# from the URL, never from a cookie, so a cached page always matches its URL.
module Localized
  extend ActiveSupport::Concern

  included do
    around_action :switch_locale
  end

  private
    def switch_locale(&)
      locale = params[:locale].presence_in(I18n.available_locales.map(&:to_s)) || I18n.default_locale
      I18n.with_locale(locale, &)
    end

    def default_url_options
      { locale: I18n.locale }
    end
end
