# frozen_string_literal: true

require 'tempfile'
require 'tmpdir'
require 'test_helper'

class IoIntegrationTest < Minitest::Test
  def test_open_print_readline_and_close
    Tempfile.create('peruby-io') do |file|
      source = <<~PERL
        open(my $fh, ">", "#{file.path}"); print $fh "one\\ntwo\\n"; close($fh);
        open($fh, "<", "#{file.path}"); my @lines=<$fh>; close($fh); print @lines;
      PERL
      stdout = StringIO.new

      Peruby::CompileUnit.new(runtime: Peruby::Runtime.new(stdout:)).run(source)

      assert_equal "one\ntwo\n", stdout.string
    end
  end

  def test_open_memory_pipe_encoding_and_failure
    stdout = StringIO.new
    source = <<~'PERL'
      my $text="old"; open(my $memory,">",\$text); print $memory "new"; close($memory);
      my $utf="é"; open(my $encoded,"<:encoding(UTF-8)",\$utf); my $char=<$encoded>; close($encoded);
      open(my $pipe,"-|","printf","pipe"); my $value=<$pipe>; close($pipe);
      print $text,":",$char,":",$value; my $ok=open(my $missing,"<","/peruby/missing");
      if (!$ok) { print ":",0+$!; }
    PERL

    Peruby::CompileUnit.new(runtime: Peruby::Runtime.new(stdout:)).run(source)

    text, error = stdout.string.rpartition(':').values_at(0, 2)
    assert_equal 'new:é:pipe', text
    assert_operator error.to_i, :>, 0
  end

  def test_record_separator_modes
    handle = Peruby::IOHandle.new(StringIO.new("a\nb\n"))

    assert_equal "a\n", handle.read_record("\n")
    assert_equal "b\n", handle.read_record(nil)
    assert_nil handle.read_record("\n")
  end

  def test_readline_context_separator_lineno_eof_and_defined_while
    stdout = StringIO.new
    source = <<~'PERL'
      my $text="a\n\nb\n\n"; open(my $fh,"<",\$text); $/=""; my @parts=<$fh>; close($fh);
      my $fixed="abcdef"; open($fh,"<",\$fixed); $/=\3; my $chunk=<$fh>; my $line=$.;
      my $zero="0"; open($fh,"<",\$zero); my $loops=0; while (<$fh>) { $loops++; }
      print scalar(@parts),":",$chunk,":",$line,":",$loops,":",$_,":",eof($fh);
    PERL

    Peruby::CompileUnit.new(runtime: Peruby::Runtime.new(stdout:)).run(source)

    assert_equal '2:abc:1:1::1', stdout.string
  end

  def test_diamond_reads_argv_files_and_stdin
    Dir.mktmpdir('peruby-argv') do |directory|
      first = File.join(directory, 'first')
      second = File.join(directory, 'second')
      File.write(first, "a\n")
      File.write(second, "c\n")
      stdout = StringIO.new
      source = %{@ARGV=(#{first.inspect},"-",#{second.inspect}); while (<>) { print "$ARGV=$_"; }}
      runtime = Peruby::Runtime.new(stdin: StringIO.new("b\n"), stdout:)

      Peruby::CompileUnit.new(runtime:).run(source)

      assert_equal "#{first}=a\n-=b\n#{second}=c\n", stdout.string
      assert_equal 3, runtime.stash.glob('.').scalar.get
    end
  end

  def test_select_and_autoflush
    stdout = StringIO.new
    stderr = StringIO.new
    source = 'select STDERR; $|=1; print "e"; select STDOUT; $|=1; print "o";'

    Peruby::CompileUnit.new(runtime: Peruby::Runtime.new(stdout:, stderr:)).run(source)

    assert_equal 'o', stdout.string
    assert_equal 'e', stderr.string
    assert stdout.sync
    assert stderr.sync
  end

  def test_file_test
    Tempfile.create('peruby-filetest') do |file|
      stdout = StringIO.new
      source = "print -e '#{file.path}', -f '#{file.path}', -s '#{file.path}';"

      Peruby::CompileUnit.new(runtime: Peruby::Runtime.new(stdout:)).run(source)

      assert_equal '110', stdout.string
    end
  end

  def test_directory_stat_and_extended_file_tests
    Dir.mktmpdir('peruby-dir') do |directory|
      File.write(File.join(directory, 'a.txt'), 'text')
      File.binwrite(File.join(directory, 'b.bin'), "a\0b")
      stdout = StringIO.new
      source = <<~PERL
        opendir(my $dh,"#{directory}"); my $before=readdir($dh); my @entries=readdir($dh); rewinddir($dh);
        my $after=readdir($dh); closedir($dh); print 1+scalar(@entries),":",$before,":",$after,":";
        my @stat=stat("#{directory}/a.txt"); print $stat[7],":",-T "#{directory}/a.txt",-B "#{directory}/b.bin";
      PERL
      Peruby::CompileUnit.new(runtime: Peruby::Runtime.new(stdout:)).run(source)
      count, before, after, rest = stdout.string.split(':', 4)
      assert_operator count.to_i, :>=, 4
      assert_equal before, after
      assert_equal '4:11', rest
    end
  end

  def test_underscore_reuses_file_test_stat
    Tempfile.create('peruby-stat-cache') do |file|
      stdout = StringIO.new
      source = "print -e '#{file.path}'; unlink '#{file.path}'; print -f _;"
      Peruby::CompileUnit.new(runtime: Peruby::Runtime.new(stdout:)).run(source)
      assert_equal '11', stdout.string
    end
  end
end
