# frozen_string_literal: true

# Operational alerts for the people running Sarau.
class AdminMailer < ApplicationMailer
  def self.recipients
    ENV.fetch("ADMIN_ALERT_EMAILS", "").split(",").map(&:strip).reject(&:empty?)
  end

  def sms_budget_reached
    @budget = PhoneVerification.daily_budget
    mail to: self.class.recipients, subject: "Sarau: daily SMS limit reached"
  end
end
