# frozen_string_literal: true

require 'test_helper'

class NodeTest < Minitest::Test
  def test_nodes_preserve_location_and_convert_recursively_to_sexp
    left = Peruby::Node::Literal.new(1, 'test.pl', 2)
    right = Peruby::Node::Variable.new(:scalar, 'x', 'test.pl', 2)
    node = Peruby::Node::Binary.new(:+, left, right, 'test.pl', 2)

    assert_equal ['test.pl', 2], [node.file, node.line]
    assert_equal [:binary, :+, [:literal, 1], [:variable, :scalar, 'x']], node.to_sexp
  end
end
