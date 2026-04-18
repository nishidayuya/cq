# frozen_string_literal: true

require "test_helper"

class CqTest < Test::Unit::TestCase
  test "VERSION" do
    assert do
      ::Cq.const_defined?(:VERSION)
    end
  end

  test "something useful" do
    assert_equal("expected", "actual")
  end
end
