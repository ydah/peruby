# frozen_string_literal: true

require 'test_helper'

class PhaseEvalIntegrationTest < Minitest::Test
  def test_begin_check_init_and_reverse_end_order
    stdout = StringIO.new
    runtime = Peruby::Runtime.new(stdout:)
    unit = Peruby::CompileUnit.new(runtime:)
    operation = unit.compile(<<~PERL)
      BEGIN { print "B"; }
      CHECK { print "C"; }
      INIT { print "I"; }
      END { print "E1"; }
      END { print "E2"; }
      print "R";
    PERL

    assert_equal 'BC', stdout.string
    runtime.run_phase(:init)
    operation.run(runtime.env, :void)
    runtime.shutdown
    assert_equal 'BCIRE2E1', stdout.string
  end

  def test_string_eval_keeps_lexicals_and_sets_error_variable
    stdout = StringIO.new
    runtime = Peruby::Runtime.new(stdout:)
    source = 'my $x=2; my $y=eval "$x+3;"; print $y,":",$@; eval "bad + ;"; print ":",$@;'

    Peruby::CompileUnit.new(runtime:).run(source)

    assert_match(/\A5::syntax error at -e line 1/, stdout.string)
  end

  def test_block_eval_catches_runtime_errors
    stdout = StringIO.new
    runtime = Peruby::Runtime.new(stdout:)

    Peruby::CompileUnit.new(runtime:).run('my $x=eval { die "boom"; }; print defined($x),":",$@;')

    assert_equal ":boom at -e line 1.\n", stdout.string
  end
end
