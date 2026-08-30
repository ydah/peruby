# frozen_string_literal: true

require 'test_helper'

class ParserExprTest < Minitest::Test
  def expression(source)
    Peruby::Parser.parse("#{source};", file: 'expr.pl').statements.first
  end

  def test_multiplication_binds_more_tightly_than_addition
    assert_equal [:binary, :+, [:literal, 2], [:binary, :*, [:literal, 3], [:literal, 4]]],
                 expression('2 + 3 * 4').to_sexp
  end

  def test_power_is_right_associative
    assert_equal [:binary, :pow, [:literal, 2], [:binary, :pow, [:literal, 3], [:literal, 2]]],
                 expression('2 ** 3 ** 2').to_sexp
  end

  def test_assignment_is_right_associative
    expected = [:assign, :'=', [:variable, :scalar, 'a'],
                [:assign, :'=', [:variable, :scalar, 'b'], [:literal, 1]]]

    assert_equal expected, expression('$a = $b = 1').to_sexp
  end

  def test_boolean_and_ternary_expressions
    assert_equal [:binary, :and, [:unary, :not, [:variable, :scalar, 'x']], [:variable, :scalar, 'y']],
                 expression('!$x && $y').to_sexp
    assert_equal :ternary, expression('$a ? $b : $c ? $d : $e').to_sexp.first
  end

  def test_comma_builds_a_flat_list
    assert_equal [:list, [[:literal, 1], [:literal, 2], [:literal, 3]]], expression('1, 2, 3').to_sexp
  end

  def test_access_and_calls
    assert_equal [:element, [:variable, :scalar, 'h'], [:literal, 'a'], :hash, true], expression('$h->{a}').to_sexp
    assert_equal [:call, 'f', [[:literal, 1], [:literal, 2]]], expression('f(1, 2)').to_sexp
    assert_equal :method_call, expression('Foo->new(1)').to_sexp.first
  end

  def test_eighty_operator_combinations
    operators = %w[+ - * / % . == != < > <= >= eq ne lt gt le ge && || // ..]
    cases = (1..4).to_a.product(operators)

    assert_operator cases.size, :>=, 80
    cases.each do |number, operator|
      assert_kind_of Peruby::Node::Binary, expression("#{number} #{operator} 2"), operator
    end
  end
end
