# frozen_string_literal: true

require 'test_helper'

class ObjectIntegrationTest < Minitest::Test
  def output(source)
    stdout = StringIO.new
    Peruby::CompileUnit.new(runtime: Peruby::Runtime.new(stdout:)).run(source)
    stdout.string
  end

  def test_bless_class_and_object_methods
    source = <<~'PERL' # rubocop:disable Style/RedundantHeredocDelimiterQuotes
      package Animal;
      sub new { my ($class)=@_; return bless {name,"cat"},$class; }
      sub speak { print $_[0]->{name}; }
      package main;
      my $animal=Animal->new(); print ref($animal),":"; $animal->speak();
    PERL

    assert_equal 'Animal:cat', output(source)
    assert_equal 'Animal', output('package Animal; my $animal=bless {}; package main; print ref($animal);')
  end

  def test_inheritance_super_and_universal_methods
    source = <<~'PERL' # rubocop:disable Style/RedundantHeredocDelimiterQuotes
      package Animal; sub speak { print "A"; }
      package Dog; our @ISA=("Animal"); sub speak { print "D"; $_[0]->SUPER::speak(); }
      package main; my $dog=bless {},"Dog";
      $dog->speak(); print ":",$dog->isa("Animal"),":",$dog->DOES("Animal"),":",ref($dog->can("speak"));
    PERL

    assert_equal 'DA:1:1:CODE', output(source)
  end

  def test_c3_mro_and_runtime_isa_changes
    source = <<~PERL
      package D; sub pick { print "D"; }
      package B; our @ISA=("D");
      package C; our @ISA=("D"); sub pick { print "C"; }
      package A; our @ISA=("B","C"); use mro 'c3';
      package main; my $object=bless {},"A"; $object->pick();
    PERL
    assert_equal 'C', output(source)

    source = 'package A; package B; sub x { print "B"; } package main; my $o=bless {},"A"; @A::ISA=("B"); $o->x();'
    assert_equal 'B', output(source)
  end

  def test_universal_version_checks_requirement
    assert_equal '1.2', output('package X; our $VERSION=1.2; package main; my $v=X->VERSION(1.1); print $v;')
    assert_raises(Peruby::PerlError) { output('package X; our $VERSION=1.2; package main; X->VERSION(2);') }
  end

  def test_dynamic_method_name_and_code_reference
    source = 'package X; sub go { print "x"; } package main; my $o=bless {},"X"; my $m="go"; $o->$m();'

    assert_equal 'x', output(source)
    code_call = 'package X; sub go { print $_[1]; } package main; my $o=bless {},"X"; my $c=\\&X::go; $o->$c(4);'
    assert_equal '4', output(code_call)
    assert_equal 'X:3', output('package X; sub go { print $_[0],":",$_[1]; } package main; X::->go(3);')
    assert_equal 'ok', output('package X; sub y {print "ok"} package main; X->y,"ignored";')
  end

  def test_autoload_sets_package_variable
    source = 'package X; sub AUTOLOAD { print $X::AUTOLOAD; } package main; my $o=bless {},"X"; $o->missing();'

    assert_equal 'X::missing', output(source)

    source = <<~PERL
      package Base; sub AUTOLOAD { print $Base::AUTOLOAD; }
      package Child; our @ISA=("Base");
      package main; my $o=bless {},"Child"; $o->missing();
    PERL
    assert_equal 'Child::missing', output(source)
    source = 'package X; sub AUTOLOAD { print "bad"; } package main; my $o=bless {},"X"; print $o->can("missing");'
    assert_equal '', output(source)
  end

  def test_print_class_method_receiver_is_not_an_indirect_filehandle
    source = 'package A; sub AUTOLOAD { $AUTOLOAD } package main; print A->missing;'

    assert_equal 'A::missing', output(source)
  end

  def test_goto_subroutine_preserves_arguments
    source = 'sub target { print $_[0]; } sub wrapper { goto &target; } wrapper("kept");'

    assert_equal 'kept', output(source)
  end

  def test_destroy_runs_on_refcount_release_and_shutdown
    source = 'package X; sub DESTROY { print "D"; } package main; my $x=bless {},"X"; undef $x;'
    stdout = StringIO.new
    runtime = Peruby::Runtime.new(stdout:, refcount: true)

    Peruby::CompileUnit.new(runtime:).run(source)
    runtime.shutdown

    assert_equal 'D', stdout.string

    stdout = StringIO.new
    runtime = Peruby::Runtime.new(stdout:)
    Peruby::CompileUnit.new(runtime:).run(source)
    assert_empty stdout.string
    runtime.shutdown
    assert_equal 'D', stdout.string

    stdout = StringIO.new
    runtime = Peruby::Runtime.new(stdout:)
    Peruby::CompileUnit.new(runtime:).run('package X; sub AUTOLOAD { print "bad"; } package main; my $x=bless {},"X";')
    runtime.shutdown
    assert_empty stdout.string
  end
end
