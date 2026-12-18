class ApplicationMailer < ActionMailer::Base
  default from: ENV.fetch("MAIL_FROM", "Sarau <no-reply@example.com>")
  layout "mailer"
end
