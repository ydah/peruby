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
    assert_equal '[1, 2]', output('use Data::Dumper qw(Dumper); print Dumper([1,2]);')
  end

  def test_json_digest_and_clone
    assert_equal '{"a":[1,2]}', output('use JSON::PP qw(encode_json); print encode_json({a=>[1,2]});')
    assert_equal '900150983cd24fb0d6963f7d28e17f72', output('use Digest::MD5 qw(md5_hex); print md5_hex("abc");')
    assert_equal '2', output('use Storable qw(dclone); my $x=dclone([1,2]); print $x->[1];')
  end
end
