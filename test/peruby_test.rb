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

  def test_cli_operation_debugging
    Tempfile.create(['program', '.pl']) do |file|
      file.write('my $x=1; print $x;')
      file.flush
      output = StringIO.new
      error = StringIO.new

      assert_equal 0, Peruby::CLI.run(['--dump-ops', file.path], out: output)
      assert_match(/Peruby::Op::Sequence/, output.string)
      assert_match(/Peruby::Op::Print/, output.string)

      assert_equal 0, Peruby::CLI.run(['--trace-ops', file.path], out: output, err: error)
      assert_match(/run Sequence/, error.string)
      assert_match(/run Declare/, error.string)

      previous_debug = ENV.fetch('PERUBY_DEBUG', nil)
      ENV['PERUBY_DEBUG'] = 'lexer,parser'
      error.truncate(0)
      error.rewind
      assert_equal 0, Peruby::CLI.run([file.path], out: output, err: error)
      assert_match(/lexer .*MY/, error.string)
      assert_match(/parser \[:program/, error.string)
    ensure
      ENV['PERUBY_DEBUG'] = previous_debug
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

  def test_cli_accepts_final_expression_without_semicolon
    output = StringIO.new

    assert_equal 0, Peruby::CLI.run(['-e', 'print "ok"'], out: output)
    assert_equal 'ok', output.string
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

  def test_cli_exit_status_runs_end_phase
    output = StringIO.new

    assert_equal 7, Peruby::CLI.run(['-e', 'END { print "done"; } exit 7;'], out: output)
    assert_equal 'done', output.string
    assert_equal 3, Peruby::CLI.run(['-e', 'END {$?=3;} exit 7;'])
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

  def test_cli_input_loop_options
    output = StringIO.new
    input = StringIO.new("a\nb\n")

    assert_equal 0, Peruby::CLI.run(['-n', '-e', 'print uc($_);'], input:, out: output)
    assert_equal "A\nB\n", output.string

    output.truncate(0)
    output.rewind
    input.rewind
    assert_equal 0, Peruby::CLI.run(['-p', '-l', '-e', '$_=uc($_);'], input:, out: output)
    assert_equal "A\nB\n", output.string
  end

  def test_cli_autosplit_and_record_separator
    output = StringIO.new

    assert_equal 0, Peruby::CLI.run(['-n', '-a', '-l', '-F', ':', '-e', 'print $F[1];'],
                                    input: StringIO.new("a:b\nc:d\n"), out: output)
    assert_equal "b\nd\n", output.string

    output.truncate(0)
    output.rewind
    assert_equal 0, Peruby::CLI.run(['-0', '-n', '-e', 'print "[$_]";'],
                                    input: StringIO.new("a\0b\0"), out: output)
    assert_equal "[a\0][b\0]", output.string
  end

  def test_cli_module_and_script_switch_options
    output = StringIO.new

    assert_equal 0, Peruby::CLI.run(['-M', 'List::Util=sum', '-m', 'JSON::PP', '-e', 'print sum(1,2,3);'], out: output)
    assert_equal '6', output.string

    Tempfile.create(['switches', '.pl']) do |file|
      file.write('print "$name:$flag";')
      file.flush
      output.truncate(0)
      output.rewind

      assert_equal 0, Peruby::CLI.run(['-s', file.path, '-name=alice', '-flag'], out: output)
      assert_equal 'alice:1', output.string
    end
  end
end
