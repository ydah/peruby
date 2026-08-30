# frozen_string_literal: true

require 'test_helper'

class EvaluatorTest < Minitest::Test
  def execute(source)
    output = StringIO.new
    runtime = Peruby::Runtime.new(stdout: output)
    Peruby::CompileUnit.new(runtime:).run(source)
    output.string
  end

  def test_hello_world
    assert_equal "Hello, World\n", execute('print "Hello, World\\n";')
  end

  def test_arithmetic_assignment_and_condition
    source = 'my $x = 2 + 3 * 4; if ($x == 14) { print $x, "\\n"; }'

    assert_equal "14\n", execute(source)
  end

  def test_while_and_compound_assignment
    source = 'my $i = 0; my $sum = 0; while ($i < 5) { $i += 1; $sum += $i; } print $sum;'

    assert_equal '15', execute(source)
  end

  def test_string_operations_and_output_separators
    source = '$, = ":"; $\\ = "!"; print "ab" x 2, "c" . "d";'

    assert_equal 'abab:cd!', execute(source)
  end

  def test_print_stderr
    stdout = StringIO.new
    stderr = StringIO.new
    runtime = Peruby::Runtime.new(stdout:, stderr:)

    Peruby::CompileUnit.new(runtime:).run('print STDERR "bad"; print "good";')

    assert_equal 'good', stdout.string
    assert_equal 'bad', stderr.string
  end
end
