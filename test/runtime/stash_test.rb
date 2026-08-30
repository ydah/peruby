# frozen_string_literal: true

require 'test_helper'

class StashTest < Minitest::Test
  def test_resolves_main_and_nested_packages
    stash = Peruby::Stash.new

    assert_equal 'main::foo', stash.glob('foo').full_name
    assert_same stash.glob('Foo::Bar::baz'), stash.glob("Foo'Bar'baz")
    assert_nil stash.fetch('missing')
  end

  def test_glob_slots_are_independent_and_replaceable
    glob = Peruby::Stash.new.glob('Foo::bar')
    implementation = -> { :ok }

    glob.scalar.set(1)
    glob.array.slot(0).set(2)
    glob.code = implementation

    assert_equal 1, glob.scalar.get
    assert_equal 2, glob.array.fetch(0)
    assert_same implementation, glob.code
    assert_instance_of Peruby::PerlHash, glob.hash
  end

  def test_package_symbols_can_be_enumerated
    stash = Peruby::Stash.new
    stash.glob('Foo::one')
    stash.glob('Foo::two')

    assert_equal %w[one two], stash.symbols('Foo').keys
    assert_empty stash.symbols('Bar')
  end
end
