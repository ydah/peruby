# frozen_string_literal: true

require_relative 'lexer_test_helper'

class VariableTest < Minitest::Test
  include LexerTestHelper

  CASES = {
    '$x' => [:SCALAR_VAR, 'x'], '@x' => [:ARRAY_VAR, 'x'], '%x' => [:HASH_VAR, 'x'],
    '&x' => [:CODE_VAR, 'x'], '*x' => [:GLOB_VAR, 'x'], '$#x' => [:ARRAY_LAST, 'x'],
    '$Foo::bar' => [:SCALAR_VAR, 'Foo::bar'], '${x}' => [:SCALAR_VAR, 'x'],
    '$$x' => [:SCALAR_DEREF, 'x'], '$_' => [:SPECIAL_VAR, '_'], '$1' => [:SPECIAL_VAR, '1'],
    '$@' => [:SPECIAL_VAR, '@'], '$!' => [:SPECIAL_VAR, '!'], '$/' => [:SPECIAL_VAR, '/'],
    '$0' => [:SPECIAL_VAR, '0'], '@ARGV' => [:ARRAY_VAR, 'ARGV'], '%ENV' => [:HASH_VAR, 'ENV'],
    '$^W' => [:SPECIAL_VAR, '^W'], '${^GLOBAL_PHASE}' => [:SCALAR_VAR, '^GLOBAL_PHASE']
  }.freeze

  def test_variable_forms
    CASES.each do |source, expected|
      assert_equal expected, lex(source).first.to_a, source
    end
  end

  def test_sigil_is_an_operator_after_a_term
    assert_equal %i[SCALAR_VAR % SCALAR_VAR], types('$x % $y')
    assert_equal %i[SCALAR_VAR & SCALAR_VAR], types('$x & $y')
    assert_equal %i[SCALAR_VAR * SCALAR_VAR], types('$x * $y')
  end
end
