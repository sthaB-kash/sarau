# frozen_string_literal: true

# A renter's complaint about a listing. Reports are kept as abuse records even
# after the listing or the reporter is deleted, with a snapshot of the listing.
class Report < ApplicationRecord
  REASONS = %w[scam fake_photos wrong_price already_taken broker_as_owner offensive other].freeze

  belongs_to :listing, optional: true
  belongs_to :reporter, class_name: "User", optional: true
  belongs_to :resolved_by, class_name: "User", optional: true

  enum :reason, REASONS.index_by(&:itself), validate: true
  enum :status, { open: "open", dismissed: "dismissed", actioned: "actioned" }, default: "open", validate: true

  validates :details, length: { maximum: 1000 }

  scope :newest_first, -> { order(created_at: :desc) }

  # One open report per person per listing is enough; a repeat updates it.
  def self.file(listing:, reporter:, reason:, details: nil)
    report = open.find_or_initialize_by(listing:, reporter:)
    report.update(reason:, details:, listing_snapshot: snapshot_of(listing))
    report
  end

  def self.snapshot_of(listing)
    { "title" => listing.title, "owner_id" => listing.user_id, "kind" => listing.kind, "price_npr" => listing.price_npr }
  end
end
