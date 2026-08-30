# frozen_string_literal: true

require 'test_helper'

class EvaluatorTest < Minitest::Test # rubocop:disable Metrics/ClassLength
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

  def test_remaining_perl_operators_and_compound_assignments
    source = <<~PERL
      my $x=1; ++$x; $x<<=2; $x|=1; $x^=3;
      my $a=1; $a||=die "bad"; my $b=0; $b&&=die "bad"; my $c; $c//=4;
      print "$x:$a:$b:$c:",6&3,":",1<<3,":",(1 xor 0),":",join(q{:},(1...3));
    PERL

    assert_equal '10:1:0:4:2:8:1:1:2:3', execute(source)
  end

  def test_range_context_and_classic_string_bitwise_semantics
    source = <<~PERL
      for (1..5) { print (($_ == 2 .. $_ == 4) ? 1 : 0); }
      print ":",join(q{:},("a".."c")),":",unpack("H*","A"|" ");
      my $x="1"; $x^="2"; print ":",unpack("H*",$x),":",unpack("H*",~"A");
    PERL

    assert_equal '01110:a:b:c:61:03:be', execute(source)
  end

  def test_arithmetic_runtime_edges_are_perl_errors
    source = <<~PERL
      eval { my $x=1/0; }; print length($@)>0;
      eval { my $x=1%0; }; print ":",length($@)>0;
      print ":<",("x" x -2),">";
    PERL

    assert_equal '1:1:<>', execute(source)
  end

  def test_optional_block_semicolons_and_print_parenthesis_precedence
    assert_equal "if\nunless\n", execute('if(1){print "if\\n"} unless(0){print "unless\\n"}')
    assert_equal '1', execute('print (9 <=> 3), "ignored";')
    assert_equal '2', execute('print scalar(keys %{ {a=>1,b=>2} });')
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

  def test_foreach_sum
    source = 'my $n = 10; my $sum = 0; for my $i (1 .. $n) { $sum += $i; } print $sum;'

    assert_equal '55', execute(source)
  end

  def test_all_loop_forms_and_aliases
    source = <<~PERL
      use strict;
      my $sum=0; for(my $i=0;$i<4;$i++){ $sum+=$i; }
      my @a=(1,2); our $x=9; for $x (@a){$x*=2;} for (@a){$_++;}
      print "$sum:$x:@a";
    PERL

    assert_equal '6:9:3 5', execute(source)
  end

  def test_loop_control_continue_and_labels
    source = <<~PERL
      my $i=0; my $out="";
      OUTER: while($i<3){
        $i++; my $j=0;
        while($j<3){$j++; $out.="$i$j"; next OUTER if $j==2;}
      } continue {$out.="c";}
      print "$i:$out";
    PERL
    assert_equal '3:1112c2122c3132c', execute(source)

    assert_equal '4:4', execute('my $i=0; my $s=0; while($i<4){$i++; redo if $i==2&&$s<3; ' \
                                'last if $i==4; $s+=$i;} print "$i:$s";')
    assert_raises(Peruby::CompileError) { execute('last;') }
    assert_raises(Peruby::CompileError) { execute('while(1){last MISSING;}') }
    assert_equal '13', execute('{print 1; last; print 2;} print 3;')
    assert_equal '113', execute('OUT: {print 1; redo OUT if $x++<1; last OUT; print 2;} print 3;')
  end

  def test_do_block_and_statement_modifiers
    assert_equal '5:3', execute('my $x=do {2+3}; my $y=0; $y=3 if $x==5; $y=9 unless 1; print "$x:$y";')
    assert_equal '3', execute('my $i=0; $i++ while $i<3; print $i;')
    assert_equal '123123', execute('print $_ for 1..3; print $_ foreach 1..3;')
    assert_equal '1', execute('sub value {return 1 if 1; 2} print value();')
    assert_equal '2', execute('last for 1..3; print 2;')
  end

  def test_package_switch_blocks_and_our_aliases
    source = <<~PERL
      use strict;
      package Foo { our $x=3; $x+=2; sub value {$x} }
      package Foo; our $y=7; package Bar; $y++;
      package main; print "$Foo::x:$Foo::y:",Foo->value,":$Bar::y";
    PERL

    assert_equal '5:8:5:', execute(source)
    assert_equal '3::', execute('package Foo; my $x=2; {package Bar; $x=3;} print "$x:$Bar::x:$Foo::x";')
  end

  def test_local_restores_every_target_and_dynamic_scope
    source = <<~PERL
      $x=1; @a=(1); %h=(a=>1); sub value {print $x;}
      {local $x=2; local $a[0]=3; local $h{a}=4; local $h{new}=5; value();
       print ":$a[0]:$h{a}:$h{new}:";}
      value(); print ":$a[0]:$h{a}:",exists $h{new};
    PERL
    assert_equal '2:3:4:5:1:1:1:', execute(source)

    assert_equal '1', execute('$x=1; eval {{local $x=2; die "stop";}}; print $x;')
    assert_equal '1', execute('$x=1; while(1){local $x=2; last;} print $x;')
    assert_equal '3b4:1a2', execute('@a=(1); %h=(a=>2); {local @a=(3); local %h=(b=>4); ' \
                                    'print @a,%h;} print q{:},@a,%h;')
    assert_equal '34:12', execute('$x=1; @x=(2); {local *x; $x=3; @x=(4); print $x,@x;} print q{:},$x,@x;')
    assert_equal 'byax', execute('$_="a"; $/="x"; {local $_="b"; local $/="y"; print $_,$/;} print $_,$/;')
  end

  def test_recursive_subroutine
    source = 'sub fib { my ($n) = @_; return $n < 2 ? $n : fib($n-1) + fib($n-2); } print fib(10);'

    assert_equal '55', execute(source)
  end

  def test_subroutine_cache_is_invalidated_by_redefinition
    source = 'sub value { return 1; } print value(); sub value { return 2; } print value();'

    assert_equal '12', execute(source)
  end

  def test_subroutine_arguments_are_aliases
    source = 'sub change { $_[0] = 5; } my $x = 1; change($x); print $x;'

    assert_equal '5', execute(source)
  end

  def test_my_initializer_sees_outer_variable
    source = 'my $x = 1; { my $x = $x + 1; print $x; } print $x;'

    assert_equal '21', execute(source)
  end

  def test_closures_capture_independent_lexicals
    source = <<~'PERL' # rubocop:disable Style/RedundantHeredocDelimiterQuotes
      sub counter { my ($n) = @_; return sub { $n += 1; }; }
      my $a = counter(0); my $b = counter(10);
      print $a->(), ',', $a->(), ',', $b->();
    PERL

    assert_equal '1,2,11', execute(source)
  end

  def test_state_is_initialized_once_per_closure
    source = <<~PERL
      sub make { return sub { state $n=0; $n+=1; return $n; }; }
      my $a=make(); my $b=make();
      print $a->(),",",$b->(),",",$a->();
    PERL

    assert_equal '1,1,2', execute(source)
  end

  def test_strict_vars_and_subs_are_compile_time_scoped
    assert_equal '1', execute('use strict; my $x=1; print $x;')
    assert_raises(Peruby::CompileError) { execute('use strict; $x=1;') }
    assert_raises(Peruby::CompileError) { execute('use strict; print bareword;') }
    assert_equal 'ok', execute('use strict; { no strict; $x="ok"; print $x; }')
    assert_equal 'word', execute('use strict qw(vars); print word;')
    assert_equal '123', execute('use strict; use vars qw($x @a %h); $x=1; @a=(2); %h=(k=>3); print $x,@a,$h{k};')
    assert_raises(Peruby::PerlError) { execute('use strict qw(refs); my $x="name"; $$x=1;') }
    assert_equal '2', execute('use strict qw(refs); {no strict qw(refs); $x="name"; $$x=2;} print $name;')
  end

  def test_warning_categories_and_global_warning_switch
    stderr = StringIO.new
    runtime = Peruby::Runtime.new(stdout: StringIO.new, stderr:)
    Peruby::CompileUnit.new(runtime:).run('use warnings; my $x; print $x; print "bad"+1; sub f {} sub f {}')

    assert_match(/Use of uninitialized value at -e line 1/, stderr.string)
    assert_match(/Argument "bad" isn't numeric at -e line 1/, stderr.string)
    assert_match(/Subroutine f redefined at -e line 1/, stderr.string)

    stderr.truncate(0)
    stderr.rewind
    Peruby::CompileUnit.new(runtime:).run('no warnings; $^W=1; my $z; print $z;')
    assert_match(/Use of uninitialized value/, stderr.string)

    stdout = StringIO.new
    stderr = StringIO.new
    runtime = Peruby::Runtime.new(stdout:, stderr:)
    source = 'sub handler { print "caught"; } $SIG{__WARN__}=\&handler; use warnings; my $z; print $z;'
    Peruby::CompileUnit.new(runtime:).run(source)
    assert_equal 'caught', stdout.string
    assert_empty stderr.string
  end

  def test_once_warning_counts_package_symbols_at_compile_time
    stderr = StringIO.new
    runtime = Peruby::Runtime.new(stdout: StringIO.new, stderr:)

    Peruby::CompileUnit.new(runtime:).run('use warnings; $lonely=1; $twice=1; print $twice;')
    assert_match(/Name "main::lonely" used only once: possible typo at -e line 1/, stderr.string)
    refute_match(/main::twice/, stderr.string)

    stderr.truncate(0)
    stderr.rewind
    Peruby::CompileUnit.new(runtime:).run('use warnings; no warnings qw(once); $quiet=1;')
    assert_empty stderr.string
  end

  def test_subroutine_prototypes_validate_arity
    assert_equal '3', execute('sub add($$) { return $_[0]+$_[1]; } print add(1,2);')
    assert_raises(Peruby::PerlError) { execute('sub add($$) { 1; } add(1);') }
    assert_raises(Peruby::PerlError) { execute('sub none() { 1; } none(1);') }
    assert_equal '112', execute('sub optional($;$) { print @_; } optional(1); optional(1,2);')
    assert_equal '03', execute('sub all(@) { print scalar(@_); } all(); all(1,2,3);')
    assert_equal 'ARRAYHASH', execute('sub refs(\@\%) { print ref($_[0]),ref($_[1]); } my @a; my %h; refs(@a,%h);')
    assert_equal '3', execute('sub scalar_arg($) { print $_[0]; } my @a=(1,2,3); scalar_arg(@a);')
    assert_equal 'ok', execute('my $f=sub () { print "ok"; }; $f->();')
    assert_equal 'ok:2', execute('sub apply(&@) { $_[0]->(); print ":",scalar(@_)-1; } apply { print "ok"; } (1,2);')
    assert_equal '7', execute('sub later; sub later {7} print later();')
  end

  def test_postfix_dereference
    assert_equal '12x3', execute('my $a=[1,2]; my $h={"x"=>3}; print $a->@*,$h->%*;')
    assert_raises(Peruby::CompileError) { execute('my $a=[]; print $a->@wrong;') }
  end

  def test_interpolation_and_heredoc
    source = "my $x = 2; print \"value=$x\\n\"; print <<EOT;\nheredoc=$x\nEOT\n"

    assert_equal "value=2\nheredoc=2\n", execute(source)

    source = "my %h=(a=>[1,2]); my @a=(3,4); print <<EOT;\n$h{a}[1]:@{[ map { $_*2 } @a ]}\nEOT\n"
    assert_equal "2:6 8\n", execute(source)
  end

  def test_recursive_interpolation_forms
    source = <<~'PERL'
      my $x="X"; my $k="a"; my %h=(a=>["A","B"]); my %s=(a=>"A",b=>"C");
      my @a=(1,2,3); my $r=\@a;
      print "$x:${x}:$h{$k}[0]:$h{a}[1]:@a[0,2]:@s{qw(a b)}:@{$r}:$#a";
    PERL
    assert_equal 'X:X:A:B:1 3:A C:1 2 3:2', execute(source)

    source = %q{sub f { return "ok"; } my @a=(1,2); print "@{[ map { $_*2 } @a ]}:${\ f() }";}
    assert_equal '2 4:ok', execute(source)
    assert_equal 'x->method', execute('my $obj="x"; print "$obj->method";')
    assert_equal '$x:@a', execute('my $x=1; my @a=(2); print "\\$x:\\@a";')
    assert_raises(Peruby::CompileError) { execute('use strict; print "text@example.com";') }
  end

  def test_backticks_capture_output_and_set_wait_status
    assert_equal 'hi:0', execute('my $out=`printf hi`; print $out,":",$?;')
    assert_equal '768', execute('`/bin/sh -c "exit 3"`; print $?;')
  end
end
