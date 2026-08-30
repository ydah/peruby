# frozen_string_literal: true

require 'test_helper'

class ParserStatementTest < Minitest::Test
  def parse(source)
    Peruby::Parser.parse(source, file: 'statement.pl')
  end

  def test_declaration_print_and_return
    program = parse('my $x = 1; print STDERR $x; return $x;')

    assert_instance_of Peruby::Node::My, program.statements[0]
    assert_equal 'STDERR', program.statements[1].handle
    assert_instance_of Peruby::Node::Return, program.statements[2]
  end

  def test_if_elsif_else
    node = parse('if ($x) { 1; } elsif ($y) { 2; } else { 3; }').statements.first

    assert_instance_of Peruby::Node::If, node
    assert_instance_of Peruby::Node::If, node.else_block
    assert_instance_of Peruby::Node::Block, node.else_block.else_block
  end

  def test_while_and_until
    nodes = parse('while ($x) { $x = $x - 1; } until ($y) { $y = 1; }').statements

    refute nodes[0].until_loop
    assert nodes[1].until_loop
  end

  def test_syntax_error_has_source_location
    error = assert_raises(Peruby::CompileError) { parse('1 + ;') }

    assert_match(/statement\.pl line 1/, error.message)
  end
end
