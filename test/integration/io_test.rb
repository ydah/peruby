# frozen_string_literal: true

require 'tempfile'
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
end
