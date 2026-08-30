# frozen_string_literal: true

require_relative 'lexer_test_helper'

class NumberTest < Minitest::Test
  include LexerTestHelper

  CASES = {
    '123' => 123, '1_000' => 1000, '0x1F' => 31, '0b1010' => 10,
    '0o17' => 15, '017' => 15, '1.5' => 1.5, '.5' => 0.5,
    '1e10' => 1e10, '1.5E-3' => 0.0015
  }.freeze

  def test_numeric_forms
    CASES.each do |source, expected|
      token = lex(source).first
      assert_equal :NUMBER, token.type
      assert_equal expected, token.value
    end
  end

  def test_version_vector
    token = lex('v5.10.1').first

    assert_equal :VERSION, token.type
    assert_equal [5, 10, 1], token.value
  end

  def test_range_after_integer_does_not_consume_the_first_dot
    assert_equal %i[NUMBER DOTDOT NUMBER], types('1..10')
    assert_equal [1, '..', 10], values('1..10')
  end
end
