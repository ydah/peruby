# frozen_string_literal: true

require 'test_helper'

class LocalStackTest < Minitest::Test
  def test_restores_glob_hash_and_array_in_reverse_order
    stack = Peruby::LocalStack.new
    glob = Peruby::Glob.new('main::x')
    hash = Peruby::PerlHash.new
    array = Peruby::PerlArray.new
    glob.scalar.set('global')
    hash.slot('key').set('old')
    array.slot(0).set('old')

    stack.within do
      stack.localize_glob(glob, :scalar).set('local')
      stack.localize_hash(hash, 'key').set('new')
      stack.localize_hash(hash, 'missing').set('new')
      stack.localize_array(array, 0).set('new')
      raise 'boom'
    end
  rescue RuntimeError
    assert_equal 'global', glob.scalar.get
    assert_equal 'old', hash.fetch('key')
    refute hash.exists?('missing')
    assert_equal 'old', array.fetch(0)
  end

  def test_mark_allows_partial_unwind
    stack = Peruby::LocalStack.new
    glob = Peruby::Glob.new('main::x')
    outer = stack.mark
    stack.localize_glob(glob, :scalar).set(1)
    inner = stack.mark
    stack.localize_glob(glob, :scalar).set(2)

    stack.unwind_to(inner)
    assert_equal 1, glob.scalar.get
    stack.unwind_to(outer)
    assert_nil glob.scalar.get
  end
end
