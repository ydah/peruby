# frozen_string_literal: true

require 'test_helper'

class InterpolationTest < Minitest::Test
  def expand(text)
    env = Peruby::Runtime.new.env
    env.fetch(:scalar, 'x').set('Value')
    env.fetch(:array, 'a').cells.concat(%w[one two].map { |value| Peruby::Scalar.new(value) })
    quote = Peruby::Lexer::Quote.new(operator: :qq, parts: [text], modifiers: '', interpolate: true)
    Peruby::Interpolation.expand(quote, env)
  end

  def test_escapes_and_variables
    assert_equal "Value one two\n\t☺", expand('$x @a\\n\\t\\x{263A}')
    assert_equal '$x @a', expand('\\$x \\@a')
  end

  def test_case_and_quote_modifiers
    assert_equal 'VALUE value Value value a\\+b', expand('\\U$x\\E \\L$x\\E \\uvalue\\E \\lValue\\E \\Qa+b\\E')
    assert_equal 'ABcdef Foo Foo fOO', expand('\\Uab\\Lcd\\Eef\\E \\L\\uFOO\\E \\ufoo \\lFOO')
    assert_equal 'a\\+b c+d', expand('\\Qa+b\\E c+d')
  end
end
