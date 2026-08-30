# frozen_string_literal: true

require_relative 'lexer_test_helper'

class IgnoredTest < Minitest::Test
  include LexerTestHelper

  def test_comments_and_pod_are_skipped
    source = "# comment\n=pod\ndocs\n=cut\n42 # trailing\n"

    assert_equal [[:NUMBER, 42]], lex(source).map(&:to_a)
  end

  def test_end_marker_preserves_data
    lexer = Peruby::Lexer.new("42;\n__DATA__\nraw\n")

    assert_equal %i[NUMBER ; DATA], lexer.tokens.map(&:type)
    assert_equal "raw\n", lexer.data
  end

  def test_bad_character_reports_location
    error = assert_raises(Peruby::CompileError) { lex("\n\u0001") }

    assert_match(/test\.pl line 2/, error.message)
  end
end
