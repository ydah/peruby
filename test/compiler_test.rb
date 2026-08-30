# frozen_string_literal: true

require 'test_helper'

class CompilerTest < Minitest::Test
  def test_rejects_unsupported_nodes_explicitly
    receiver = Peruby::Node::Literal.new('Object', 'test.pl', 1)
    node = Peruby::Node::MethodCall.new(receiver, 'missing', [], 'test.pl', 1)

    error = assert_raises(Peruby::CompileError) { Peruby::Compiler.new.compile(node) }
    assert_match(/Unsupported syntax node/, error.message)
  end
end
