# frozen_string_literal: true

module ApplicationHelper
  # The current page in the other language, keeping the query string, for the
  # one-tap language switch.
  def other_locale_path
    other = I18n.locale == :ne ? "en" : "ne"
    pattern = %r{\A/(ne|en)(?=/|\z)}
    path = request.path.match?(pattern) ? request.path.sub(pattern, "/#{other}") : "/#{other}"
    request.query_string.present? ? "#{path}?#{request.query_string}" : path
  end

  def other_locale_name
    I18n.locale == :ne ? "English" : "नेपाली"
  end

  # Public pages may be cached by the CDN, so they must not carry a CSRF token,
  # a session cookie or anything about the visitor. Controllers set this.
  def public_page?
    controller.instance_variable_get(:@public_page) == true
  end

  def page_title(title = nil)
    [ title.presence, t("app.name") ].compact.join(" | ")
  end

  # Where the account tab goes. Until the account page exists, sign-in.
  def account_tab_path
    new_verification_path
  end
end
