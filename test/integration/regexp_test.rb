# frozen_string_literal: true

require 'test_helper'

class RegexpIntegrationTest < Minitest::Test
  def evaluate(source, context: :void)
    Peruby::CompileUnit.new.run(source, context:)
  end

  def output(source)
    stdout = StringIO.new
    Peruby::CompileUnit.new(runtime: Peruby::Runtime.new(stdout:)).run(source)
    stdout.string
  end

  def test_match_binding_captures_and_default_subject
    assert_equal 'b:b:abc', output('$_ = "abc"; print /a(.)c/, ":", $1, ":", $&;')
    assert_equal '1', output('my $s = "abc"; print $s =~ /^abc$/;')
    assert_equal '1', output('my $s = "abc"; print $s !~ /z/;')
  end

  def test_match_list_context_and_global_matching
    values = evaluate('my $s = "a1b2"; $s =~ /(\\d)/g;', context: :list)

    assert_equal %w[1 2], values.map(&:get)
  end

  def test_global_scalar_context_advances_pos_and_handles_zero_width
    source = 'my $s = "ab"; my $a = $s =~ /./g; my $b = $s =~ /./g; print $a, $b;'

    assert_equal '11', output(source)
    assert_equal '1', output('my $s = "a"; my $a = $s =~ /(?=a)/g; my $b = $s =~ /(?=a)/g; print $a, $b;')
  end

  def test_match_state_is_dynamic_in_blocks
    source = '"outer" =~ /(out)/; { "inner" =~ /(in)/; print $1; } print $1;'

    assert_equal 'inout', output(source)

    source = 'sub inner { "inner" =~ /(in)/; print $1; } "outer" =~ /(out)/; inner(); print $1;'
    assert_equal 'inout', output(source)
  end

  def test_match_offsets_named_captures_and_surrounding_text
    source = '"zabq" =~ /(?<x>a)(?<y>b)/; print $`, ":", $\', ":", $-[0], ":", $+[0], ":", $+{x};'

    assert_equal 'z:q:1:3:a', output(source)
  end

  def test_pattern_interpolation
    assert_equal '1', output('my $pattern = "a.c"; print "a.c" =~ /$pattern/;')
    assert_equal '1', output("print '$pattern' =~ /\\$pattern/;")
  end

  def test_qr_value
    value = evaluate('qr/foo/i;', context: :scalar)

    assert_equal 'Regexp', value.ref_string
    assert_equal '(?^i:foo)', Peruby::Conv.to_str(value)
  end

  def test_qr_can_be_bound_from_a_variable
    assert_equal '1', output('my $r = qr/foo/; print "food" =~ $r;')
    assert_equal '1', output('my $r = qr/foo/i; print "FOO" =~ /$r/;')
  end

  def test_substitution_and_non_destructive_substitution
    assert_equal '2:b1b2', output('my $s = "a1a2"; my $n = $s =~ s/a/b/g; print $n, ":", $s;')
    assert_equal 'abc:Abc', output('my $s = "abc"; my $r = $s =~ s/a/A/r; print $s, ":", $r;')
    assert_equal 'b-a', output('my $s = "ab"; $s =~ s/(a)(b)/$2-$1/; print $s;')
  end

  def test_substitution_e_modifier
    assert_equal '6', output('$_ = "3"; s/(\\d+)/$1 * 2/e; print $_;')
    assert_equal '3', output('my $s="2"; $s =~ s/(\\d+)/"$1+1"/ee; print $s;')
  end

  def test_transliteration
    assert_equal '3:ABC', output('my $s = "abc"; my $n = $s =~ tr/a-z/A-Z/; print $n, ":", $s;')
    assert_equal 'abc:ABC', output('my $s = "abc"; my $r = $s =~ tr/a-z/A-Z/r; print $s, ":", $r;')
    assert_equal '3:abc', output('my $s = "abc"; my $n = $s =~ tr/a-z//; print $n, ":", $s;')
    assert_equal '2:aa', output('my $s = "abba"; my $n = $s =~ tr/b//d; print $n, ":", $s;')
    assert_equal '3:aXbX', output('my $s = "a12b3"; my $n = $s =~ tr/0-9/X/s; print $n, ":", $s;')
    assert_equal 'bb', output('my $s="ba"; $s =~ tr/a/b/s; print $s;')
    assert_equal '3:aXXX', output('my $s="abc1"; my $n=$s =~ tr/a/X/c; print $n,":",$s;')
  end

  def test_split_variants
    assert_equal ':a', output('$, = ":"; my $s = ",a,,"; print split(/,/, $s);')
    assert_equal 'a:b', output('$, = ":"; my $s = "  a  b "; print split(" ", $s);')
    assert_equal 'abc', output('my $s = "abc"; print split(//, $s);')
    assert_equal 'a:bc', output('$,=":"; my $s="abc"; print split(//,$s,2);')
    assert_equal 'a:,:b:,', output('$, = ":"; my $s = "a,b,"; print split(/(,)/, $s);')
    assert_equal 'a::', output('$, = ":"; my $s = "a,,"; print split(/,/, $s, -1);')
    assert_equal 'a:b', output('$, = ":"; print split /,/, "a,b";')
  end
end
