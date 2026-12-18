# frozen_string_literal: true

# Base for the Administrate resource pages under /admin. Access rules come from
# StaffOnly; what each role may see comes from the Admin:: Pundit policies.
module Admin
  class ApplicationController < Administrate::ApplicationController
    include StaffOnly
    include Administrate::Punditize

    rescue_from Pundit::NotAuthorizedError, with: -> { head :not_found }

    private
      def policy_namespace
        [ :admin ]
      end

      def pundit_user
        current_user
      end

      # Never load full-size photos or N+1 owners in tables.
      def default_sorting_attribute
        :created_at
      end

      def default_sorting_direction
        :desc
      end
  end
end
