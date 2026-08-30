# frozen_string_literal: true

require 'test_helper'

class CoreModulesIntegrationTest < Minitest::Test
  def output(source)
    stdout = StringIO.new
    Peruby::CompileUnit.new(runtime: Peruby::Runtime.new(stdout:)).run(source)
    stdout.string
  end

  def test_scalar_and_list_util
    source = <<~PERL
      use Scalar::Util qw(blessed reftype looks_like_number);
      my $r=bless {},"X";
      print blessed($r),":",reftype($r),":",looks_like_number("1.2");
    PERL

    assert_equal 'X:HASH:1', output(source)
  end

  def test_posix_data_dumper_and_paths
    source = <<~PERL
      use POSIX qw(floor ceil); use File::Basename qw(basename dirname);
      print floor(2.9),":",ceil(2.1),":",basename("/a/b.txt"),":",dirname("/a/b.txt");
    PERL

    assert_equal '2:3:b.txt:/a', output(source)
    assert_equal "$VAR1 = [\n          1,\n          2\n        ];\n",
                 output('use Data::Dumper qw(Dumper); print Dumper([1,2]);')
  end

  def test_json_digest_and_clone
    assert_equal '{"a":[1,2]}', output('use JSON::PP qw(encode_json); print encode_json({a=>[1,2]});')
    assert_equal '900150983cd24fb0d6963f7d28e17f72', output('use Digest::MD5 qw(md5_hex); print md5_hex("abc");')
    assert_equal '2', output('use Storable qw(dclone); my $x=dclone([1,2]); print $x->[1];')
  end

  def test_extended_list_util
    source = <<~PERL
      use List::Util qw(first reduce any all none sum sum0 uniq pairs);
      my @a=(1,2,2,3);
      print first { $_>1 } @a,":",reduce { $a+$b } @a,":",any { $_==3 } @a,":",
            all { $_>0 } @a,":",none { $_<0 } @a,":",defined(sum()),":",sum0(),":",uniq(@a),":";
      my @pairs=pairs(@a); print $pairs[0][1];
    PERL

    assert_equal '2:8:1:1:1::0:123:2', output(source)
  end

  def test_encode_hires_filetemp_and_constants
    source = <<~PERL
      use Encode qw(encode decode); use Time::HiRes qw(gettimeofday); use File::Temp qw(tempfile);
      use Fcntl qw(O_RDONLY SEEK_SET); use Errno qw(ENOENT); use POSIX qw(INT_MAX);
      my @clock=gettimeofday(); my ($fh,$name)=tempfile("peruby");
      print decode("UTF-8",encode("UTF-8","é")),":",scalar(@clock),":",-e $name,":",
            O_RDONLY,":",SEEK_SET,":",ENOENT,":",INT_MAX>0; close($fh); unlink($name);
    PERL

    assert_equal 'é:2:1:0:0:2:1', output(source)
  end

  def test_getopt_long_and_parent
    source = <<~PERL
      use Getopt::Long qw(GetOptions); @ARGV=("--name=bob","--flag","rest"); my ($name,$flag);
      GetOptions("name=s"=>\\$name,"flag"=>\\$flag); print "$name:$flag:@ARGV:";
      package Base; sub value { 7 } package Child; use parent qw(-norequire Base);
      package main; my $child=bless {},"Child"; print $child->value;
    PERL

    assert_equal 'bob:1:rest:7', output(source)
  end

  def test_getopt_long_consumes_separate_typed_value
    source = <<~PERL
      use Getopt::Long qw(GetOptions); @ARGV=("--name","bob","--count","3","rest");
      my ($name,$count); GetOptions("name=s"=>\\$name,"count=i"=>\\$count);
      print "$name:$count:@ARGV";
    PERL

    assert_equal 'bob:3:rest', output(source)
  end

  def test_posix_strftime_uses_perl_broken_down_time_arguments
    assert_equal '2000-01-01', output('use POSIX qw(strftime); print strftime("%Y-%m-%d",0,0,0,1,0,100);')
  end

  def test_core_module_functions_allow_qualified_calls
    assert_equal '2', output('use POSIX (); print POSIX::floor(2.9);')
  end

  def test_carp_includes_the_call_location
    stderr = StringIO.new
    runtime = Peruby::Runtime.new(stderr:)

    Peruby::CompileUnit.new(runtime:, file: 'carp.pl').run('use Carp qw(carp); carp("bad");')

    assert_equal "bad at carp.pl line 1.\n", stderr.string
  end

  def test_data_dumper_handles_recursive_references
    source = 'use Data::Dumper qw(Dumper); my $value=[]; push @$value,$value; print Dumper($value);'

    assert_equal "$VAR1 = [\n          $VAR1\n        ];\n", output(source)
  end

  def test_encode_and_decode_distinguish_bytes_from_characters
    source = <<~PERL
      use Encode qw(encode decode); my $bytes=encode("ISO-8859-1","é");
      print unpack("H*",$bytes),":",decode("ISO-8859-1",$bytes);
    PERL

    assert_equal 'e9:é', output(source)
  end

  def test_list_util_uniq_stringifies_and_reduce_localizes_a_and_b
    source = <<~PERL
      use List::Util qw(reduce uniq); our $a=99; our $b=98;
      my $sum=reduce { $a+$b } (1,2,3); print "$sum:$a:$b:",join(":",uniq(1,"1",1.0));
    PERL

    assert_equal '6:99:98:1', output(source)
  end

  def test_remaining_core_module_entry_points
    sha = 'ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad'
    assert_equal sha, output('use Digest::SHA qw(sha256_hex); print sha256_hex("abc");')
    assert_equal 'a/b', output('use File::Spec qw(catfile); print catfile("a","b");')
    assert_equal "1..1\nok 1 - simple\n", output('use Test::Simple tests=>1; ok(1,"simple");')
    assert_equal '1', output('use utf8; use feature qw(state); use integer; use bytes; print 1;')
  end

  def test_overload_conversions_operators_and_comparison
    source = <<~PERL
      package Number;
      use overload '""'=>'as_string', '0+'=>'as_num', 'bool'=>'as_bool', '+'=>'add',
                   '=='=>'equal', 'neg'=>'negative', 'abs'=>'absolute', fallback=>1;
      sub new { bless {v=>$_[1]},$_[0] } sub as_string { "N".$_[0]{v} } sub as_num { $_[0]{v} }
      sub as_bool { $_[0]{v} != 0 } sub add { $_[0]{v}+$_[1] } sub equal { $_[0]{v}==$_[1] }
      sub negative { -$_[0]{v} } sub absolute { abs($_[0]{v}) }
      package main; my $number=Number->new(3);
      print $number,":",0+$number,":",$number+4,":",$number==3,":",-$number,":",abs($number),":",
            $number ? 1:0;
    PERL

    assert_equal 'N3:3:7:1:-3:3:1', output(source)
  end
end
