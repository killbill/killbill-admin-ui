# frozen_string_literal: true

module Kaui
  module PermissionsHelper
    def can_close_account?
      is_authorized_when = true
      is_authorized_when &= can? :cancel, Kaui::Subscription
      is_authorized_when &= can? :pause_resume, Kaui::Subscription
      is_authorized_when &= can? :add, Kaui::Tag
      is_authorized_when &= can? :item_adjust, Kaui::Invoice

      is_authorized_when
    end

    # The Kaui administration screens (tenants, users, roles) are not for the users who signed in through the Cognito token
    # exchange, unless they hold the *:* role.
    #
    # This lives in a helper (made available to every controller by Kaui::Engine) and not in Kaui::EngineController: the Kaui
    # navbar and settings sidebar are also rendered by the controllers of the plugin UI engines, which do not inherit from
    # Kaui::EngineController. For instance the Plugins page (KPM::PluginsController < KPM::EngineController < ApplicationController)
    # renders the kaui/layouts/kaui_setting_sidebar template. Kaui::EngineController has its own copy for its before_action.
    def kaui_admin_screens_allowed?
      user = respond_to?(:current_user) ? current_user : nil
      return true unless user.respond_to?(:cognito_principal?) && user.cognito_principal?

      # Every controller answers to current_ability (CanCan), but it is a Kaui::Ability only for the Kaui controllers
      ability = controller.is_a?(Kaui::EngineController) ? controller.current_ability : Kaui::Ability.new(user)
      ability.can?(:manage, :all)
    end
  end
end
