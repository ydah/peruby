# frozen_string_literal: true

require 'test_helper'

class CompilerTest < Minitest::Test
  def test_rejects_unsupported_nodes_explicitly
    type = Data.define(:file, :line)
    Peruby::Node.const_set(:UnsupportedForTest, type)
    node = type.new('test.pl', 1)

    error = assert_raises(Peruby::CompileError) { Peruby::Compiler.new.compile(node) }
    assert_match(/Unsupported syntax node/, error.message)
  ensure
    Peruby::Node.send(:remove_const, :UnsupportedForTest)
  end
end
