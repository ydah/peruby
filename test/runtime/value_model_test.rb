# frozen_string_literal: true

require 'test_helper'

class ValueModelTest < Minitest::Test
  def test_scalar_cells_can_be_shared
    cell = Peruby::Scalar.new(1)
    left = Peruby::PerlArray.new([cell])
    right = Peruby::PerlArray.new([cell])

    left.slot(0).set(2)

    assert_equal 2, right.fetch(0)
    refute_same cell, cell.copy
  end

  def test_array_fetch_does_not_vivify_but_slot_does
    array = Peruby::PerlArray.new

    assert_nil array.fetch(3)
    assert_empty array.cells
    assert_nil array.slot(3).get
    assert_equal 4, array.size
    assert_equal 3, array.last_index
  end

  def test_array_negative_indices_and_last_index_assignment
    array = Peruby::PerlArray.new([1, 2, 3].map { |value| Peruby::Scalar.new(value) })

    assert_equal 3, array.fetch(-1)
    assert_nil array.fetch(-4)
    assert_raises(Peruby::PerlError) { array.slot(-4) }

    array.last_index = 1
    assert_equal [1, 2], array.cells.map(&:get)
    array.last_index = 3
    values = array.cells.map { |cell| cell&.get }
    assert_equal [1, 2, nil, nil], values
    array.last_index = -1
    assert_empty array.cells
  end

  def test_hash_stringifies_keys
    hash = Peruby::PerlHash.new
    hash.slot(1).set('one')

    assert_equal 'one', hash.fetch('1')
    assert hash.exists?(1)
    assert_equal ['1'], hash.keys
    assert_equal 'one', hash.delete(1)
    refute hash.exists?('1')
  end

  def test_reference_kinds_and_blessing
    array_ref = Peruby::Ref.new(Peruby::PerlArray.new)

    assert_equal 'ARRAY', array_ref.kind
    assert_equal 'ARRAY', array_ref.ref_string
    array_ref.blessed = 'Example'
    assert_equal 'Example', array_ref.ref_string
    assert_equal 'REF', Peruby::Ref.new(Peruby::Scalar.new(array_ref)).kind
  end
end
