# frozen_string_literal: true

require_relative 'lexer_test_helper'

class QuoteLikeTest < Minitest::Test
  include LexerTestHelper

  def quote(source)
    lex(source).first.value
  end

  def test_nested_and_escaped_delimiters
    assert_equal ['a(b)c'], quote('q(a(b)c)').parts
    assert_equal ['a\\}b'], quote('q{a\\}b}').parts
  end

  def test_two_part_operators
    assert_equal [%w[a b], 'gi'], [quote("s{a}\n {b}gi").parts, quote("s{a}\n {b}gi").modifiers]
    assert_equal %w[a b], quote('s#a#b#').parts
    assert_equal %w[a-z A-Z], quote('tr/a-z/A-Z/').parts
  end

  def test_quote_word_and_regexp
    assert_equal ['a b  c'], quote('qw(a b  c)').parts
    assert_equal 'i', quote('qr/x/i').modifiers
    refute quote("m'$x'").interpolate
  end

  def test_unterminated_quote_reports_an_error
    error = assert_raises(Peruby::CompileError) { lex('q{missing') }

    assert_match(/Can't find string terminator/, error.message)
  end
end
