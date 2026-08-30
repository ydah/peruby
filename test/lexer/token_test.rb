# frozen_string_literal: true

require_relative 'lexer_test_helper'

class TokenTest < Minitest::Test
  include LexerTestHelper

  def test_every_token_has_a_location
    tokens = lex("$x = 1;\nprint $x;")

    assert_equal [1, 1], [tokens.first.line, tokens.first.column]
    print_token = tokens.find { |token| token.type == :PRINT }
    assert_equal ['test.pl', 2, 1], [print_token.file, print_token.line, print_token.column]
  end

  def test_token_can_be_displayed
    token = lex('42').first

    assert_equal [:NUMBER, 42], token.to_a
    assert_match(/test\.pl:1:1 NUMBER 42/, token.to_s)
  end
end
