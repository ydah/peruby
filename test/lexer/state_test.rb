# frozen_string_literal: true

require_relative 'lexer_test_helper'

class StateTest < Minitest::Test
  include LexerTestHelper

  def test_five_expect_states_are_defined
    assert_equal %i[state term operator block ref], Peruby::Lexer::State::STATES
  end

  def test_terms_and_operators_transition_state
    lexer = Peruby::Lexer.new('$x + 1')

    assert_equal :SCALAR_VAR, lexer.next_token.type
    assert_equal :operator, lexer.state.expect
    assert_equal :+, lexer.next_token.type
    assert_equal :term, lexer.state.expect
    assert_equal :NUMBER, lexer.next_token.type
    assert_equal :operator, lexer.state.expect
  end

  def test_bracket_stack_remembers_kinds
    assert_equal %i[{ SCALAR_VAR ; }], types('{ $x; }')
    assert_equal %i[HASHREF_LBRACE STRING FATCOMMA NUMBER }], types('+{a => 1}').drop(1)
    assert_equal %i[SCALAR_VAR SUBSCRIPT_LBRACE BAREWORD }], types('$h{a}')
  end

  def test_unmatched_brackets_fail_at_eof
    error = assert_raises(Peruby::CompileError) { lex('(1') }

    assert_match(/Unmatched \( at test\.pl line 1/, error.message)
  end

  def test_anonymous_subroutine_is_a_term_at_eof
    tokens = Peruby::Lexer.new('sub {2}', implicit_semicolon: true).tokens

    assert_equal %i[SUB { NUMBER ; } ;], tokens.map(&:type)
  end

  def test_arrow_state_ends_after_code_and_dynamic_method_calls
    source = '$code->(); my $x; $object->$method(); my $y;'
    my_tokens = Peruby::Lexer.new(source).tokens.count { |token| token.type == :MY }

    assert_equal 2, my_tokens
  end
end
