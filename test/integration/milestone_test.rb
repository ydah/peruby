# frozen_string_literal: true

require 'test_helper'

class MilestoneTest < Minitest::Test
  def output(source)
    stdout = StringIO.new
    Peruby::CompileUnit.new(runtime: Peruby::Runtime.new(stdout:)).run(source)
    stdout.string
  end

  def test_m4_collections_sort_and_printf
    source = <<~'PERL'
      my @words = split /\s+/, "the quick brown fox";
      my %seen;
      $seen{$_}++ for @words;
      for my $w (sort keys %seen) { printf "%-6s %d\n", $w, $seen{$w}; }
    PERL

    assert_equal "brown  1\nfox    1\nquick  1\nthe    1\n", output(source)
  end

  def test_m6_object_chain
    source = <<~'PERL'
      package Counter;
      sub new { my ($c, %a) = @_; bless { n => $a{start} // 0 }, $c }
      sub inc { $_[0]{n}++; $_[0] }
      sub val { $_[0]{n} }
      package main;
      my $c = Counter->new(start => 5);
      $c->inc->inc;
      print $c->val, "\n";
    PERL

    assert_equal "7\n", output(source)
  end

  def test_map_and_grep_alias_default_variable
    source = 'my @a=(1,2,3); my @b=map { $_ *= 2; $_ } @a; my @c=grep { $_ > 3 } @b; print @a,":",@c;'

    assert_equal '246:46', output(source)
  end

  def test_m7_pragmas_and_list_util
    source = <<~'PERL'
      use strict; use warnings;
      use List::Util qw(sum max);
      my @n = (3, 1, 4, 1, 5, 9, 2, 6);
      printf "sum=%d max=%d\n", sum(@n), max(@n);
    PERL

    assert_equal "sum=31 max=9\n", output(source)
  end

  def test_use_constant_changes_following_lexing
    assert_equal '3.14159', output('use constant PI => 3.14159; print PI;')
  end
end
