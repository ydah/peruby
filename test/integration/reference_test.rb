# frozen_string_literal: true

require 'test_helper'

class ReferenceIntegrationTest < Minitest::Test
  def output(source)
    stdout = StringIO.new
    runtime = Peruby::Runtime.new(stdout:)
    Peruby::CompileUnit.new(runtime:).run(source)
    stdout.string
  end

  def test_scalar_array_hash_and_nested_references
    assert_equal '4:SCALAR', output('my $x=3; my $r=\\$x; $$r=4; print $x, ":", ref($r);')
    assert_equal '7:ARRAY', output('my @a=(1,2); my $r=\\@a; $r->[1]=7; print $a[1], ":", ref($r);')
    assert_equal 'REF', output('my $x=1; my $r=\\\\$x; print ref($r);')
    assert_equal '2', output('my $r=[[1,2]]; print $r->[0][1];')
    assert_equal 'SCALAR:SCALAR', output('$,=":"; my @a=(1,2); my @r=\\(@a); print ref($r[0]),ref($r[1]);')
  end

  def test_explicit_dereference_forms
    assert_equal '12', output('my $r=[1,2]; print @$r;')
    assert_equal '12', output('my $r=[1,2]; print @{$r};')
    assert_equal '2', output('my $r=[1,2]; print $r->[1];')
    assert_equal '12', output('my $r=[1,2]; print @$r[0,1];')
    assert_equal '2', output('my $r=[1,2]; print $$r[1];')
  end

  def test_code_reference
    assert_equal 'CODEx', output('my $c=sub { print "x"; }; print ref($c); $c->();')
    assert_equal 'CODEy', output('sub f { print "y"; } my $c=\\&f; print ref($c); $c->();')
    assert_equal 'z', output('sub f { print "z"; } my $c=\\&f; &$c;')
    assert_equal '7', output('sub f { print $_[0]; } my $c=\\&f; sub wrap { &$c; } wrap(7);')
  end

  def test_autovivification_and_arrow_omission
    assert_equal '1', output('my %h; $h{a}{b}{c}=1; print $h{a}{b}{c};')
    assert_equal '9', output('my $r; $r->[0]{a}[1]=9; print $r->[0]{a}[1];')
    assert_equal '12', output('my %h; push @{$h{list}},1; push @{$h{list}},2; print @{$h{list}};')
    assert_equal '11', output('my %h; $h{a}{b}=1; print exists $h{a}{b}; print delete $h{a}{b}; print exists $h{a}{b};')
  end

  def test_array_slice_and_assignment
    assert_equal '12', output('my @a=(0,1,2,3); print @a[1,2];')
    assert_equal '0893', output('my @a=(0,1,2,3); @a[1,2]=(8,9); print @a;')
    assert_equal '1:2', output('$,=":"; my %h=(a,1,b,2); print @h{a,b};')
    assert_equal 'a:1:b:2', output('$,=":"; my %h=(a,1,b,2); print %h{a,b};')
    assert_equal '1:b:3:d', output('$,=":"; my @a=(a,b,c,d); print %a[1,3];')
  end

  def test_delete_array_slice_preserves_safe_undef_cells
    source = <<~PERL
      my @a=(0,1,2,3); my @deleted=delete @a[1,3];
      print join(":",@deleted),"|",join(":",map { defined($_) ? $_ : "u" } @a),"|";
      map { $_=9 unless defined($_) } @a; print join(":",@a);
    PERL

    assert_equal '1:3|0:u:2|0:9:2', output(source)
  end
end
