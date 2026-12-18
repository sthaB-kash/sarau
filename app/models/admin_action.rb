# frozen_string_literal: true

# The audit log: who did what, to what, when and why. Rows are never changed or
# removed: the model is read-only once saved, and a database trigger refuses
# UPDATE and DELETE even outside the app.
class AdminAction < ApplicationRecord
  ACTIONS = %w[promote_admin change_role change_listing_limit hide_listing restore_listing dismiss_report
               ban_user unban_user].freeze

  validates :action, inclusion: { in: ACTIONS }
  validates :actor_label, presence: true

  scope :newest_first, -> { order(created_at: :desc, id: :desc) }

  # +actor+ is nil for actions the system takes by itself.
  def self.record(actor:, action:, target: nil, reason: nil, metadata: {})
    create!(actor_id: actor&.id, actor_label: actor ? "#{actor.role}:#{actor.id} #{actor.display_name}" : "system",
            action:, target_type: target&.class&.name, target_id: target&.id, reason:, metadata:)
  end

  def readonly?
    persisted? || super
  end
end
