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

  def test_dynamic_method_name_and_code_reference
    source = 'package X; sub go { print "x"; } package main; my $o=bless {},"X"; my $m="go"; $o->$m();'

    assert_equal 'x', output(source)
  end

  def test_autoload_sets_package_variable
    source = 'package X; sub AUTOLOAD { print $X::AUTOLOAD; } package main; my $o=bless {},"X"; $o->missing();'

    assert_equal 'X::missing', output(source)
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
  end
end
