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

  def test_phases_share_lexicals_declared_before_them
    stdout = StringIO.new
    runtime = Peruby::Runtime.new(stdout:)
    source = <<~PERL
      my $root;
      BEGIN { $root = 2 }
      my ($left, @right);
      BEGIN { $left = 5; push @right, 6 }
      my ($overwrite, @values) = (7, 8);
      BEGIN { $overwrite = 9; push @values, 10 }
      my ($hash_head, %values_by_name) = (11, a, 12);
      BEGIN { $hash_head = 13; $values_by_name{b} = 14 }
      sub value { my $call; BEGIN { $call = 3 } defined($call) ? $call : "u" }
      CHECK { $root++ }
      INIT { $root++ }
      END { print $root }
      print $root, ":", value(), ":", value(), ":", $left, ":", scalar(@right), ":", $right[0],
            ":", $overwrite, ":", scalar(@values), ":", $values[0], ":";
      print $hash_head, ":", scalar(keys %values_by_name), ":", $values_by_name{a},
            ":", defined($values_by_name{b}) ? $values_by_name{b} : "u", ":";
    PERL

    Peruby::CompileUnit.new(runtime:).run(source)
    runtime.shutdown

    assert_equal '4:3:u:5:1:6:7:1:8:11:1:12:u:4', stdout.string
  end

  def test_loop_lexicals_are_visible_inside_phases_without_leaking_after_the_loop
    source = <<~PERL
      for (my $i; 0;) { BEGIN { $i = 2 } }
      BEGIN { print defined($i) ? $i : "u" }
      for my $j (1) { BEGIN { $j = 3 } CHECK { print $j } END { print $j } }
    PERL

    stdout = StringIO.new
    runtime = Peruby::Runtime.new(stdout:)
    Peruby::CompileUnit.new(runtime:).run(source)
    runtime.shutdown

    assert_equal 'u33', stdout.string
  end

  def test_begin_shares_named_state_pads_but_anonymous_closures_start_fresh
    source = <<~PERL
      use feature qw(state);
      state $top; BEGIN { $top = 2 }
      state @items; BEGIN { push @items, 3 }
      state @reset = (1); BEGIN { push @reset, 9 }
      sub named { state $value; BEGIN { $value = 4 } defined($value) ? $value : "u" }
      my $anonymous = sub { state $value; BEGIN { $value = 5 } defined($value) ? $value : "u" };
      print $top, ":", scalar(@items), ":", $items[0], ":", scalar(@reset), ":", $reset[0],
            ":", named(), ":", named(), ":", $anonymous->(), ":", $anonymous->();
    PERL

    assert_equal '2:1:3:1:1:4:4:u:u', execute(source)
  end

  def test_phases_keep_their_compile_time_package
    stdout = StringIO.new
    runtime = Peruby::Runtime.new(stdout:)
    Peruby::CompileUnit.new(runtime:).run('package Foo; BEGIN {$x=1;} INIT {$x++;} END {$x++; print $x,q{:},$main::x;}')
    runtime.shutdown

    assert_equal '3:', stdout.string
  end

  def test_string_eval_keeps_lexicals_and_sets_error_variable
    stdout = StringIO.new
    runtime = Peruby::Runtime.new(stdout:)
    source = 'my $x=2; my $y=eval "$x+3;"; print $y,":",$@; eval "bad + ;"; print ":",$@;'

    Peruby::CompileUnit.new(runtime:).run(source)

    assert_match(/\A5::syntax error at -e line 1/, stdout.string)
    assert_equal '2:2:', execute(%q(package Foo; eval '$x=2; sub value {$x}'; package main;
                                    print $Foo::x,":",Foo->value,":",$main::x;))
  end

  def test_string_eval_uses_compile_pipeline_and_inherits_pragmas
    source = <<~PERL
      my $x=1; eval q{BEGIN {$x=2} $x++;}; print $x,":",$@;
      my $inside=eval q{use strict; $undeclared=1;}; print ":",defined($inside),":",length($@)>0;
      use strict; my $outer=eval q{$also_undeclared=1;}; print ":",defined($outer),":",length($@)>0;
      no strict; my $name="dynamic"; eval q{use strict "refs"; 1;}; $$name=7; print ":",$dynamic,":",$@;
    PERL

    assert_equal '3:::1::1:7:', execute(source)
  end

  def test_begin_blocks_are_validated_before_execution
    source = 'my $result=eval q{use strict; BEGIN {$bad=1} 1;}; '
    source += 'print defined($result),":",length($@)>0,":",$main::bad;'

    assert_equal ':1:', execute(source)
    assert_raises(Peruby::CompileError) { execute('use strict; BEGIN {$bad=1}') }
  end

  def test_string_eval_can_return_a_closure_without_a_final_semicolon
    source = 'my $f=eval q{my $x=2; sub {$x++}}; print ref($f),":",$f->(),":",$f->(),":",$@;'

    assert_equal 'CODE:2:3:', execute(source)
  end

  def test_block_eval_catches_runtime_errors
    stdout = StringIO.new
    runtime = Peruby::Runtime.new(stdout:)

    Peruby::CompileUnit.new(runtime:).run('my $x=eval { die "boom"; }; print defined($x),":",$@;')

    assert_equal ":boom at -e line 1.\n", stdout.string
    assert_equal "boom at -e line 3.\n", execute("\n\neval { die \"boom\"; }; print $@;")
    assert_equal "boom\n", execute('eval { die "boom\\n"; }; print $@;')
  end

  def test_eval_return_does_not_return_from_enclosing_subroutine
    source = 'sub f { eval { return 7; }; return 9; } print f();'

    assert_equal '9', execute(source)
  end

  def test_die_handler_and_object_error
    source = <<~'PERL'
      package X; package main;
      my $object=bless {}, "X";
      sub handler { print ref($_[0]), ":"; }
      $SIG{__DIE__}=\&handler;
      eval { die $object; };
      print ref($@);
    PERL

    assert_equal 'X:X', execute(source)
  end

  def test_nested_eval_restores_successful_error_value
    source = 'eval { eval { die "inner"; }; print $@; }; print ":",$@;'

    assert_equal "inner at -e line 1.\n:", execute(source)
  end

  private

  def execute(source)
    stdout = StringIO.new
    Peruby::CompileUnit.new(runtime: Peruby::Runtime.new(stdout:)).run(source)
    stdout.string
  end
end
