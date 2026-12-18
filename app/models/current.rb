# frozen_string_literal: true

# Per-request state: the signed-in session and its user.
class Current < ActiveSupport::CurrentAttributes
  attribute :session
  delegate :user, to: :session, allow_nil: true
end
