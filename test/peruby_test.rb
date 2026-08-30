# frozen_string_literal: true

require 'test_helper'
require 'peruby/cli'
require 'tempfile'
require 'tmpdir'

class PerubyTest < Minitest::Test
  def test_has_a_version
    refute_empty Peruby::VERSION
  end

  def test_cli_prints_version
    output = StringIO.new

    assert_equal 0, Peruby::CLI.run(['--version'], out: output)
    assert_equal "peruby #{Peruby::VERSION}\n", output.string
  end

  def test_cli_dumps_tokens
    Tempfile.create(['program', '.pl']) do |file|
      file.write('$x = 1;')
      file.flush
      output = StringIO.new

      assert_equal 0, Peruby::CLI.run(['--dump-tokens', file.path], out: output)
      assert_match(/SCALAR_VAR "x"/, output.string)
      assert_match(/NUMBER 1/, output.string)
    end
  end

  def test_cli_dumps_ast
    Tempfile.create(['program', '.pl']) do |file|
      file.write('1 + 2;')
      file.flush
      output = StringIO.new

      assert_equal 0, Peruby::CLI.run(['--dump-ast', file.path], out: output)
      assert_match(/\[:binary, :\+/, output.string)
    end
  end

  def test_cli_executes_code_and_checks_syntax
    output = StringIO.new

    assert_equal 0, Peruby::CLI.run(['-e', 'print "ok\\n";'], out: output)
    assert_equal "ok\n", output.string

    output.truncate(0)
    output.rewind
    assert_equal 0, Peruby::CLI.run(['-c', '-e', '1 + 1;'], out: output)
    assert_equal "-e syntax OK\n", output.string
  end

  def test_cli_formats_compile_and_runtime_errors
    error = StringIO.new

    assert_equal 0, Peruby::CLI.run(['-e', 'warn "careful";'], err: error)
    assert_equal "careful at -e line 1.\n", error.string

    error.truncate(0)
    error.rewind
    assert_equal 1, Peruby::CLI.run(['-e', 'die "boom";'], err: error)
    assert_equal "boom at -e line 1.\n", error.string

    error.truncate(0)
    error.rewind
    assert_equal 1, Peruby::CLI.run(['-e', '1 + ;'], err: error)
    assert_match(/syntax error at -e line 1/, error.string)
    assert_match(/Execution of -e aborted due to compilation errors\./, error.string)
  end

  def test_cli_adds_module_search_path
    Dir.mktmpdir do |directory|
      File.write(File.join(directory, 'Example.pm'), 'package Example; print "M"; 1;')
      output = StringIO.new

      assert_equal 0, Peruby::CLI.run(['-I', directory, '-e', 'use Example; print "S";'], out: output)
      assert_equal 'MS', output.string
    end
  end

  def test_cli_can_select_tree_interpreter
    output = StringIO.new

    assert_equal 0, Peruby::CLI.run(['--interpreter=tree', '-e', 'my $x=1; $x+=2; print $x;'], out: output)
    assert_equal '3', output.string
  end
end
