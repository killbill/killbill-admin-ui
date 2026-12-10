# frozen_string_literal: true

require 'test_helper'

module Kaui
  class RoleDefinitionsControllerTest < Kaui::FunctionalTestHelper
    test 'should instantiate RoleDefinition class' do
      get :new
      role_definition = assigns(:role_definition)

      assert_not_nil role_definition
      assert_instance_of Kaui::RoleDefinition, role_definition
      assert_response :success
    end

    test 'should return an error if no parameter role definition is passed' do
      post :create

      role_definition = assigns(:role_definition)

      assert_nil role_definition
      assert_equal 'Required parameter missing: role_definition', flash[:error]
      assert_response :redirect
    end

    test 'should create a new role definition' do
      role_definition = {}

      role_definition['role'] = "test#{SecureRandom.base64(9).gsub(%r{[/+=]}, '')}"
      role_definition['permissions'] = 'account:delete_emails,account:add_emails'

      post :create, params: { role_definition: }

      assert_redirected_to role_definitions_path
      assert_equal "Role '#{role_definition['role']}' was successfully created", flash[:notice]
    end

    test 'should not send a blank role name to Kill Bill' do
      create_called = false
      Kaui::RoleDefinition.stub(:post, ->(*) { create_called = true }) do
        post :create, params: { role_definition: { role: '   ', permissions: 'account:view' } }
      end

      assert_not create_called
      assert_equal 'Role name cannot be blank', flash[:error]
      assert_response :success
      assert_equal 'account:view', assigns(:role_definition).permissions
    end

    test 'should return an error if there is a error while creating role' do
      role_definition = {}

      role_definition['role'] = "test#{SecureRandom.base64(9).gsub(%r{[/+=]}, '')}"
      role_definition['permissions'] = 'account:delete_emails,account:add_emails'

      post :create, params: { role_definition:, reason: SecureRandom.base64(4000), comment: SecureRandom.base64(4000) }
      assert_match 'Error while creating role', flash[:error]
      assert_response :success
    end

    test 'should render the roles table that is filled from the server' do
      roles = [Kaui::RoleDefinition.new(role: 'b_role', permissions: ['invoice:view']),
               Kaui::RoleDefinition.new(role: 'a_role', permissions: %w[account:create account:update])]

      Kaui::RoleDefinition.stub(:find_all, roles) do
        get :index
      end

      assert_response :success
      assert_equal 2, assigns(:max_nb_records)
      assert_nil assigns(:list_unsupported)
      assert_select 'table#role-definitions-table tbody tr', count: 0
      assert_select 'script', text: %r{role_definitions/pagination\.json}
    end

    test 'should paginate role definitions on the server' do
      roles = Array.new(5) { |i| Kaui::RoleDefinition.new(role: "role_#{i}", permissions: ['invoice:view']) }.reverse

      Kaui::RoleDefinition.stub(:find_all, roles) do
        get :pagination, params: { draw: 1, start: 2, length: 2 }, format: :json
      end

      assert_response :success
      json = JSON.parse(response.body)
      assert_equal 5, json['recordsTotal']
      assert_equal 5, json['recordsFiltered']
      assert_equal(%w[role_2 role_3], json['data'].map { |row| Nokogiri::HTML.fragment(row[0]).text })
    end

    test 'should search role definitions by role name or permission on the server' do
      roles = [Kaui::RoleDefinition.new(role: 'finance', permissions: ['invoice:view']),
               Kaui::RoleDefinition.new(role: 'support', permissions: ['account:view']),
               Kaui::RoleDefinition.new(role: 'ops', permissions: ['Invoice:create'])]

      Kaui::RoleDefinition.stub(:find_all, roles) do
        get :pagination, params: { draw: 1, start: 0, length: 10, search: { value: 'FINANCE' } }, format: :json
        json = JSON.parse(response.body)
        assert_equal 3, json['recordsTotal']
        assert_equal 1, json['recordsFiltered']
        assert_equal(['finance'], json['data'].map { |row| Nokogiri::HTML.fragment(row[0]).text })

        get :pagination, params: { draw: 2, start: 0, length: 10, search: { value: 'invoice' } }, format: :json
        assert_equal(%w[finance ops], JSON.parse(response.body)['data'].map { |row| Nokogiri::HTML.fragment(row[0]).text })

        get :pagination, params: { draw: 3, start: 0, length: 10, search: { value: 'nomatch' } }, format: :json
        assert_empty JSON.parse(response.body)['data']
      end
    end

    test 'should link to the edit page of each listed role' do
      roles = [Kaui::RoleDefinition.new(role: 'finance', permissions: ['invoice:view'])]

      Kaui::RoleDefinition.stub(:find_all, roles) do
        get :pagination, params: { draw: 1, start: 0, length: 10 }, format: :json
      end

      row = JSON.parse(response.body)['data'].first
      assert_includes row[0], "href=\"#{edit_role_definition_path('finance')}\""
      assert_equal 'invoice:view', row[1]
      assert_includes row[2], "href=\"#{edit_role_definition_path('finance')}\""
    end

    test 'should list roles without a name without linking to their edit page' do
      roles = [Kaui::RoleDefinition.new(role: '', permissions: ['invoice:view']),
               Kaui::RoleDefinition.new(role: nil, permissions: ['account:view']),
               Kaui::RoleDefinition.new(role: 'finance', permissions: ['invoice:view'])]

      Kaui::RoleDefinition.stub(:find_all, roles) do
        get :pagination, params: { draw: 1, start: 0, length: 10 }, format: :json
      end

      assert_response :success
      data = JSON.parse(response.body)['data']
      assert_equal 3, data.size
      unnamed = data.reject { |row| row[0].include?('finance') }
      assert_equal 2, unnamed.size
      unnamed.each do |row|
        assert_not_includes row[0], 'href'
        assert_equal '', row[2]
      end
      assert_equal(%w[account:view invoice:view], unnamed.pluck(1).sort)
    end

    test 'should handle servers that cannot list role definitions' do
      unsupported = ->(*) { raise KillBillClient::API::ClientError.new(nil, Struct.new(:code, :body).new('405', '')) }
      Kaui::RoleDefinition.stub(:find_all, unsupported) do
        get :index
      end

      assert_response :success
      assert_equal 0, assigns(:max_nb_records)
      assert assigns(:list_unsupported)
    end

    test 'should edit and update a role definition' do
      role_name = "test#{SecureRandom.base64(9).gsub(%r{[/+=]}, '')}"
      post :create, params: { role_definition: { role: role_name, permissions: 'account:delete_emails' } }
      assert_redirected_to role_definitions_path
      assert_equal "Role '#{role_name}' was successfully created", flash[:notice]

      get :edit, params: { id: role_name }
      assert_response :success
      assert_equal role_name, assigns(:role_definition).role
      assert_equal 'account:delete_emails', assigns(:role_definition).permissions

      assert_select "input#role_definition_role[readonly][value='#{role_name}']"
      assert_select 'form input[name=_method][value=put]'
      assert_select 'button[type=submit]', text: /Update Role/

      put :update, params: { id: role_name, role_definition: { role: role_name, permissions: 'account:delete_emails,account:add_emails' } }
      assert_redirected_to role_definitions_path
      assert_equal "Role '#{role_name}' was successfully updated", flash[:notice]

      get :edit, params: { id: role_name }
      # Kill Bill does not preserve the order of the permissions
      assert_equal %w[account:add_emails account:delete_emails], assigns(:role_definition).permissions.split(',').sort
    end

    test 'should redirect to the roles list when the role does not exist' do
      get :edit, params: { id: "missing#{SecureRandom.hex(4)}" }

      assert_redirected_to role_definitions_path
      assert_match 'was not found', flash[:error]
    end
  end
end
