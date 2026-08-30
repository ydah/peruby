# frozen_string_literal: true

require 'test_helper'
require 'rbconfig'

class BuiltinIntegrationTest < Minitest::Test
  def output(source)
    stdout = StringIO.new
    Peruby::CompileUnit.new(runtime: Peruby::Runtime.new(stdout:)).run(source)
    stdout.string
  end

  def test_string_and_format_builtins
    source = 'printf "%s:%d:%s:%s", uc("ab"), length("xyz"), substr("abcd",1,2), join("-",1,2,3);'

    assert_equal 'AB:3:bc:1-2-3', output(source)
    assert_equal "hello\n", output('say "hello";')
    assert_equal '2:4', output('print index("banana","na"),":",rindex("banana","na");')
    assert_equal 'bc:aXYd', output('my $s="abcd"; my $old=substr($s,1,2,"XY"); print $old,":",$s;')
    assert_equal 'bc:aZZd', output('my $s="abcd"; my $old=substr($s,1,2); substr($s,1,2)="ZZ"; print $old,":",$s;')
    assert_equal 'bcd:aX', output('my $s="abcd"; my $old=substr($s,1); substr($s,1)="X"; print $old,":",$s;')
  end

  def test_array_hash_and_context_builtins
    source = '$,=":"; my @a=(1,2,3); print pop(@a),shift(@a),unshift(@a,8),reverse(@a);'

    assert_equal '3:1:2:2:8', output(source)
    assert_equal 'a:1:b:2', output('$,=":"; my %h=(a,1,b,2); print %h;')
    assert_equal 'a:1:b:2:done', output(<<~PERL)
      my %h=(a=>1,b=>2); my ($k,$v)=each %h; print "$k:$v:";
      my ($k2,$v2)=each %h; print "$k2:$v2:"; my $end=each %h; print defined($end) ? "bad" : "done";
    PERL
    assert_equal '123', output('my @a=(3,1,2); print sort { $a <=> $b } @a;')
    assert_equal '321', output('sub descending { $b <=> $a } my @a=(3,1,2); print sort descending @a;')
    assert_equal 'a1a2b', output('my @a=("a1","b","a2"); print sort { substr($a,0,1) cmp substr($b,0,1) } @a;')
    assert_equal '246:2', output('my @a=(1,2,3); my @b=map $_*=2,@a; my $n=grep $_>3,@b; print @a,":",$n;')
    assert_equal '3:1894', output('my @a=(1,2,3,4); my $last=splice(@a,1,2,8,9); print $last,":",@a;')
    assert_equal '34:12', output('my @a=(1,2,3,4); my @removed=splice(@a,-2); print @removed,":",@a;')
    assert_equal '234:15', output('my @a=(1,2,3,4,5); my @removed=splice(@a,1,-1); print @removed,":",@a;')
    assert_equal '7', output('sub first { return shift; } print first(7);')
  end

  def test_numeric_and_pack_builtins
    assert_equal '3:4:255:8', output('print int(3.9),":",sqrt(16),":",hex("ff"),":",oct("10");')
    assert_equal '4142', output('print unpack("H*",pack("A2","AB"));')
    assert_equal '4:123:1', output('my @t=times; print scalar(@t),":",srand(123),":",getppid>0;')
    assert_match(/\A9:70:.*1970\z/, output('my @t=localtime(0); print scalar(@t),":",$t[5],":",scalar(localtime(0));'))
  end

  def test_pack_templates_and_unpack_context
    source = <<~PERL
      my $packed=pack("A4a4Z4nNvVCcsSlLqQH4h4x2","xy","zw","hi",4660,305419896,4660,305419896,
                      255,-1,-2,65535,-2,4294967295,-2,4294967295,"12ab","12ab");
      $,="|"; print unpack("A4a4Z4nNvVCcsSlLqQH4h4",$packed);
    PERL
    expected = ['xy', "zw\0\0", 'hi', 4660, 305_419_896, 4660, 305_419_896, 255, -1, -2, 65_535, -2,
                4_294_967_295, -2, 4_294_967_295, '12ab', '12ab'].join('|')

    assert_equal expected, output(source)
    assert_equal '65', output('my $packed=pack("C2",65,66); my $first=unpack("C2",$packed); print $first;')
  end

  def test_process_status_fork_exec_and_signals
    assert_equal '1792', output("system(#{RbConfig.ruby.inspect},\"-e\",\"exit 7\"); print $?;")
    source = <<~PERL
      my $pid=fork;
      if ($pid) { my $got=waitpid($pid,0); print $got==$pid,":",$?; }
      else { exec(#{RbConfig.ruby.inspect},"-e","exit 7"); }
    PERL
    assert_equal '1:1792', output(source)
    assert_equal 'S', output('sub caught { print "S"; } $SIG{USR1}=\&caught; kill("USR1",$$); sleep(0.01);')
  ensure
    Signal.trap('USR1', 'DEFAULT')
  end
end
