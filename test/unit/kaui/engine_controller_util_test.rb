# frozen_string_literal: true

require 'test_helper'

module Kaui
  class EngineControllerUtilTest < ActiveSupport::TestCase
    include Kaui::EngineControllerUtil

    FakeResponse = Struct.new(:code, :body)

    # Net::HTTP returns Kill Bill error bodies as ASCII-8BIT: a non-JSON body with non-ASCII characters (e.g. the
    # Tomcat HTML 404 page) used to end up as binary in the flash and break the session cookie serialization
    test 'as_string returns valid UTF-8 for a binary non-JSON Kill Bill error body' do
      body = '<html><head><title>HTTP Status 404 – Not Found</title></head></html>'.b
      error = KillBillClient::API::NotFound.new(nil, FakeResponse.new('404', body))

      message = as_string(error)

      assert_equal Encoding::UTF_8, message.encoding
      assert message.valid_encoding?
      assert_includes message, 'HTTP Status 404 – Not Found'
      assert_nothing_raised { ActiveSupport::JSON.encode(error: message) }
    end

    test 'as_string_from_response replaces invalid UTF-8 bytes' do
      message = as_string_from_response("Bad \xFF byte".b)

      assert_equal Encoding::UTF_8, message.encoding
      assert message.valid_encoding?
      assert_equal "Bad \uFFFD byte", message
    end

    test 'as_string_from_response extracts the message of a binary JSON body' do
      message = as_string_from_response('{"message":"Compte introuvable – 404"}'.b)

      assert_equal Encoding::UTF_8, message.encoding
      assert_includes message, 'Compte introuvable – 404'
    end
  end
end
