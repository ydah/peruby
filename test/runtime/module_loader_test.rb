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
end
