# frozen_string_literal: true

require 'test_helper'

# Stand-in for the controllers of the plugin UI engines (e.g. KPM::PluginsController < KPM::EngineController < ApplicationController):
# they do not inherit from Kaui::EngineController, but their views render the Kaui settings sidebar.
class OtherEngineSidebarController < ApplicationController
  def index
    render template: 'kaui/layouts/kaui_setting_sidebar', layout: false
  end
end

module Kaui
  # The Kaui settings sidebar relies on kaui_admin_screens_allowed?, which must be available to the views of the
  # controllers that are not Kaui::EngineController ones (otherwise the Plugins page fails with an undefined method error).
  #
  # Kill Bill is stubbed (the session is valid, the permissions are given by the test).
  class OtherEngineSettingsSidebarTest < ActionDispatch::IntegrationTest
    include Devise::Test::IntegrationHelpers

    Subject = Struct.new(:principal, :is_authenticated)

    setup do
      Kaui::ApplicationRecord.subclasses.each(&:delete_all)

      Rails.application.routes.draw do
        mount Kaui::Engine => '/kaui', :as => 'kaui_engine'
        get '/other_engine/sidebar' => 'other_engine_sidebar#index'
      end
    end

    teardown do
      Rails.application.reload_routes!
    end

    test 'renders the admin screens links for a regular user' do
      user = Kaui::User.create!(kb_username: 'admin', kb_session_id: 'session')

      get_sidebar(user, %w[*:*])

      assert_response :ok
      assert_match(/Tenants/, response.body)
      assert_match(/Users/, response.body)
      assert_match(/Roles/, response.body)
    end

    test 'hides the admin screens links from a bearer user without the *:* role' do
      user = Kaui::User.create!(kb_username: 'cognito:alice@acme.com', kb_session_id: 'session')

      get_sidebar(user, %w[account:item_adjust])

      assert_response :ok
      assert_match(/Tag Definitions/, response.body)
      assert_no_match(/Tenants/, response.body)
      assert_no_match(/Users/, response.body)
      assert_no_match(/Roles/, response.body)
    end

    test 'renders the admin screens links for a bearer user holding the *:* role' do
      user = Kaui::User.create!(kb_username: 'cognito:alice@acme.com', kb_session_id: 'session')

      get_sidebar(user, %w[*:*])

      assert_response :ok
      assert_match(/Tenants/, response.body)
      assert_match(/Users/, response.body)
      assert_match(/Roles/, response.body)
    end

    private

    def get_sidebar(user, permissions)
      subject = Subject.new(user.kb_username, true)
      KillBillClient::Model::Security.stub(:find_subject, subject) do
        Kaui::User.stub(:do_find_permissions, permissions) do
          KillBillClient::Model::NodesInfo.stub(:nodes_info, []) do
            sign_in user, scope: :user
            get '/other_engine/sidebar'
          end
        end
      end
    end
  end
end
