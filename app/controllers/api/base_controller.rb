# frozen_string_literal: true

# JSON API. ActionController::API has no session, cookies or CSRF, so responses
# are identical for every caller and safe for the CDN to cache.
class Api::BaseController < ActionController::API
  rate_limit to: 300, within: 1.minute, with: -> { render json: { error: "rate_limited" }, status: :too_many_requests }

  rescue_from ActiveModel::ValidationError do |error|
    render json: { error: "invalid_parameters", details: error.model.errors.to_hash(true) }, status: :bad_request
  end
end
