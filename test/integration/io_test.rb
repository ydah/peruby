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

  def test_record_separator_modes
    handle = Peruby::IOHandle.new(StringIO.new("a\nb\n"))

    assert_equal "a\n", handle.read_record("\n")
    assert_equal "b\n", handle.read_record(nil)
    assert_nil handle.read_record("\n")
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
        opendir(my $dh,"#{directory}"); my @entries=readdir($dh); rewinddir($dh);
        my $first=readdir($dh); closedir($dh); print scalar(@entries),":",$first,":";
        my @stat=stat("#{directory}/a.txt"); print $stat[7],":",-T "#{directory}/a.txt",-B "#{directory}/b.bin";
      PERL
      Peruby::CompileUnit.new(runtime: Peruby::Runtime.new(stdout:)).run(source)
      count, first, rest = stdout.string.split(':', 3)
      assert_operator count.to_i, :>=, 4
      assert_equal '.', first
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
