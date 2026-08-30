# frozen_string_literal: true

require 'fileutils'
require 'tmpdir'
require 'test_helper'

class ModuleLoaderTest < Minitest::Test
  def test_require_searches_inc_and_only_loads_once
    Dir.mktmpdir('peruby-inc') do |directory|
      FileUtils.mkdir_p(File.join(directory, 'Example'))
      File.write(File.join(directory, 'Example', 'Once.pm'), 'print "loaded"; 1;')
      stdout = StringIO.new
      runtime = Peruby::Runtime.new(stdout:)
      runtime.stash.glob('INC').array.cells.replace([Peruby::Scalar.new(directory)])

      Peruby::CompileUnit.new(runtime:).run('require Example::Once; require Example::Once;')

      assert_equal 'loaded', stdout.string
      assert_equal File.join(directory, 'Example', 'Once.pm'), runtime.stash.glob('INC').hash.fetch('Example/Once.pm')
    end
  end

  def test_require_rejects_false_module
    Dir.mktmpdir('peruby-inc') do |directory|
      File.write(File.join(directory, 'False.pm'), '0;')
      runtime = Peruby::Runtime.new
      runtime.stash.glob('INC').array.cells.replace([Peruby::Scalar.new(directory)])

      error = assert_raises(Peruby::PerlError) { Peruby::CompileUnit.new(runtime:).run('require False;') }

      assert_match(/did not return a true value/, error.message)
    end
  end

  def test_internal_module_registration_dsl
    Peruby.define_module('Peruby::LoaderTest') { |runtime| runtime.stash.glob('loader_test').scalar.set(42) }
    runtime = Peruby::Runtime.new

    assert_equal 1, runtime.module_loader.require_module('Peruby::LoaderTest')
    assert_equal 42, runtime.stash.glob('loader_test').scalar.get
    assert_equal '(peruby internal)', runtime.stash.glob('INC').hash.fetch('Peruby/LoaderTest.pm')
  end

  def test_inc_code_hook_supplies_module_source
    stdout = StringIO.new
    runtime = Peruby::Runtime.new(stdout:)
    source = <<~'PERL'
      sub hook { my $source='package Hooked; sub value { 42 } 1;'; return \$source; }
      unshift @INC, \&hook; require Hooked; print Hooked->value;
    PERL

    Peruby::CompileUnit.new(runtime:).run(source)

    assert_equal '42', stdout.string
    assert_equal '(INC hook)', runtime.stash.glob('INC').hash.fetch('Hooked.pm')
  end

  def test_use_import_version_no_and_empty_import_list
    Dir.mktmpdir('peruby-use') do |directory|
      File.write(File.join(directory, 'Greeting.pm'), <<~PERL)
        package Greeting; our $VERSION=1.5;
        sub greet($) { print $_[0]; } sub import { print "I"; } sub unimport { print "U"; } 1;
      PERL
      stdout = StringIO.new
      runtime = Peruby::Runtime.new(stdout:)
      runtime.stash.glob('INC').array.cells.unshift(Peruby::Scalar.new(directory))

      Peruby::CompileUnit.new(runtime:).run('use v5.10; use Greeting 1.2 qw(greet); greet("x"); no Greeting;')

      assert_equal 'IUx', stdout.string
      assert_raises(Peruby::PerlError) { Peruby::CompileUnit.new(runtime:).compile('use Greeting 2.0 ();') }
    end
  end

  def test_ruby_module_dsl_installs_prototyped_subs
    Peruby.define_module('Native::Math') do
      export_ok :double
      sub(:double, proto: '$') { |_env, args, _context| Peruby::Conv.to_num(args.first.get) * 2 }
    end
    stdout = StringIO.new

    Peruby::CompileUnit.new(runtime: Peruby::Runtime.new(stdout:)).run(
      'use Native::Math qw(double); print double(4);'
    )

    assert_equal '8', stdout.string
  end

  def test_exporter_style_default_exports
    Dir.mktmpdir('peruby-exporter') do |directory|
      File.write(File.join(directory, 'DefaultExport.pm'), <<~PERL)
        package DefaultExport; use Exporter qw(import); our @EXPORT=qw(answer); sub answer { 42 } 1;
      PERL
      stdout = StringIO.new
      runtime = Peruby::Runtime.new(stdout:)
      runtime.stash.glob('INC').array.cells.unshift(Peruby::Scalar.new(directory))

      Peruby::CompileUnit.new(runtime:).run('use DefaultExport; print answer();')

      assert_equal '42', stdout.string
    end
  end

  def test_use_lib_changes_compile_time_module_search_path
    Dir.mktmpdir('peruby-lib') do |directory|
      File.write(File.join(directory, 'FromLib.pm'), 'package FromLib; sub value { 9 } 1;')
      stdout = StringIO.new
      source = %(use lib "#{directory}"; use FromLib qw(value); print value();)

      Peruby::CompileUnit.new(runtime: Peruby::Runtime.new(stdout:)).run(source)

      assert_equal '9', stdout.string
    end
  end
end
